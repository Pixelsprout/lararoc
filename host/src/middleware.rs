//! The app middleware of each group, the Inertia middleware with the app's `share!`, and the
//! count of Roc threads that one request holds.

use std::sync::Arc;
use std::sync::atomic::{AtomicU32, Ordering::Relaxed};

use laravel::http::{Middleware, MiddlewareConfig, MiddlewareGroup, Next, Request, Response};
use laravel::inertia::{self, Props};

use crate::bridge::describe::{GroupsDescription, MiddlewareDescription};
use crate::bridge::{self, Reply, Snapshot};
use crate::context::{self, Context};

const GLOBAL: u8 = 0;
const WEB: u8 = 1;
const API: u8 = 2;

/// The header that carries the peak count when `ROC_THREADS=1`.
const THREADS_HEADER: &str = "x-roc-threads";

pub fn register(config: &mut MiddlewareConfig, groups: GroupsDescription) {
    if counting() {
        config.prepend(CountThreads);
    }
    for (index, description) in groups.global.into_iter().enumerate() {
        let mut group = MiddlewareGroup::new();
        append(&mut group, GLOBAL, index as u64, description);
        config.append(group);
    }
    config.web(|web| {
        for (index, description) in groups.web.into_iter().enumerate() {
            append(web, WEB, index as u64, description);
        }
    });
    config.api(|api| {
        for (index, description) in groups.api.into_iter().enumerate() {
            append(api, API, index as u64, description);
        }
    });
}

fn append(target: &mut MiddlewareGroup, group: u8, index: u64, description: MiddlewareDescription) {
    if description.kind == "inertia" {
        let error_page = Some(description.error_page).filter(|page| !page.is_empty());
        target.append(inertia::middleware(RocInertia { group, index, error_page }));
    } else {
        target.append(RocMiddleware { group, index });
    }
}

pub fn snapshot(request: &Request) -> Snapshot {
    Snapshot { method: request.method().to_string(), path: request.path().to_string() }
}

struct RocMiddleware {
    group: u8,
    index: u64,
}

impl Middleware for RocMiddleware {
    async fn handle(&self, request: Request, next: Next) -> laravel::Result<Response> {
        let (group, index) = (self.group, self.index);
        let snapshot = snapshot(&request);
        let context = Context::capture().with_session(&request).with_next(request, next);
        let (reply, held) = context::enter_with(context, move || bridge::middleware::handle(group, index, snapshot)).await?;
        if reply.kind == 7 {
            let response = held.ok_or_else(|| laravel::abort_with(500, "a middleware returned a response that next.run! did not give"))?;
            return Ok(if response.status().as_u16() == reply.status { response } else { response.with_status(reply.status) });
        }
        crate::laravel_app::respond(reply)
    }
}

struct RocInertia {
    group: u8,
    index: u64,
    error_page: Option<String>,
}

impl inertia::Middleware for RocInertia {
    fn share(&self, request: &Request) -> impl Future<Output = laravel::Result<Props>> + Send {
        let (group, index) = (self.group, self.index);
        let snapshot = snapshot(request);
        let context = Context::capture().with_session(request);
        async move {
            let (reply, _) = context::enter_with(context, move || bridge::middleware::share(group, index, snapshot)).await?;
            if reply.kind != 6 {
                return Err(error(reply));
            }
            let shared: serde_json::Value =
                serde_json::from_str(&reply.a).map_err(|_| laravel::abort_with(500, "share! did not give JSON"))?;
            let serde_json::Value::Object(fields) = shared else {
                return Err(laravel::abort_with(500, "share! must give a record"));
            };
            let mut props = Props::new();
            for (key, value) in fields {
                props.insert(key, value);
            }
            Ok(props)
        }
    }

    fn error_page(&self) -> Option<&str> {
        self.error_page.as_deref()
    }
}

fn error(reply: Reply) -> laravel::Error {
    match reply.kind {
        4 => laravel::abort(reply.status),
        _ => laravel::abort_with(500, reply.a),
    }
}

fn counting() -> bool {
    std::env::var("ROC_THREADS").is_ok_and(|value| value == "1")
}

/// The Roc threads that one request holds at the same time. An inline entry adds none.
#[derive(Default)]
pub struct Threads {
    now: AtomicU32,
    peak: AtomicU32,
}

impl Threads {
    pub fn enter(&self) {
        let now = self.now.fetch_add(1, Relaxed) + 1;
        self.peak.fetch_max(now, Relaxed);
    }

    pub fn leave(&self) {
        self.now.fetch_sub(1, Relaxed);
    }
}

tokio::task_local! {
    static THREADS: Arc<Threads>;
}

/// The count of the request on this task, when `ROC_THREADS=1`.
pub fn threads() -> Option<Arc<Threads>> {
    THREADS.try_with(Arc::clone).ok()
}

/// The first global middleware. It reports the peak in a response header.
struct CountThreads;

impl Middleware for CountThreads {
    async fn handle(&self, request: Request, next: Next) -> laravel::Result<Response> {
        let threads = Arc::new(Threads::default());
        let mut response = THREADS.scope(Arc::clone(&threads), next.run(request)).await;
        let peak = threads.peak.load(Relaxed).to_string();
        response.headers_mut().insert(THREADS_HEADER, peak.parse().expect("a number is a header value"));
        Ok(response)
    }
}
