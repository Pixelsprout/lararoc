//! The app middleware of each group, the Inertia middleware with the app's `share!`, and the
//! count of Roc threads that one request holds.

use std::sync::Arc;
use std::sync::atomic::{AtomicU32, Ordering::Relaxed};

use laravel::axum::http::request::Parts;
use laravel::http::header::HeaderName;
use laravel::http::{HeaderValue, Middleware, MiddlewareConfig, MiddlewareGroup, Next, Request, Response};
use laravel::inertia::{self, Props};

use crate::bridge::describe::{GroupsDescription, MiddlewareDescription};
use crate::bridge;
use crate::routing::{capture, snapshot};
use crate::context::{self, Context};
use crate::roc_platform_abi::Group;

/// The header that carries the peak count when `ROC_THREADS=1`.
const THREADS_HEADER: &str = "x-roc-threads";

pub fn register(config: &mut MiddlewareConfig, groups: GroupsDescription) {
    if counting() {
        config.prepend(CountThreads);
    }
    for (index, description) in groups.global.into_iter().enumerate() {
        let mut group = MiddlewareGroup::new();
        append(&mut group, Group::Global, index as u64, description);
        config.append(group);
    }
    config.web(|web| {
        for (index, description) in groups.web.into_iter().enumerate() {
            append(web, Group::Web, index as u64, description);
        }
    });
    config.api(|api| {
        for (index, description) in groups.api.into_iter().enumerate() {
            append(api, Group::Api, index as u64, description);
        }
    });
}

fn append(target: &mut MiddlewareGroup, group: Group, index: u64, description: MiddlewareDescription) {
    if description.kind == "inertia" {
        let error_page = Some(description.error_page).filter(|page| !page.is_empty());
        target.append(KeepParts);
        target.append(inertia::middleware(RocInertia { group, index, error_page }));
    } else {
        target.append(RocMiddleware { group, index });
    }
}

struct RocMiddleware {
    group: Group,
    index: u64,
}

impl Middleware for RocMiddleware {
    async fn handle(&self, request: Request, next: Next) -> laravel::Result<Response> {
        let (group, index) = (self.group, self.index);
        let (snapshot, session, context) = capture(&request);
        let (request, parts) = copy_parts(request);
        let context = context.with_parts(parts).with_next(request, next);
        let (reply, held) = context::enter_with(context, move || bridge::middleware::handle(group, index, snapshot)).await?;
        if let bridge::Reply::Downstream { status, headers } = reply {
            let response = held.ok_or_else(|| laravel::abort_with(500, "a middleware returned a response that next.run! did not give"))?;
            let response = if response.status().as_u16() == status { response } else { response.with_status(status) };
            return replace_headers(response, &headers);
        }
        crate::routing::respond(reply, session.as_ref())
    }
}

/// `laravel-rust` keeps `Request::parts` private. The `Auth` effects need the parts, so the host
/// takes a copy through `into_http`.
fn copy_parts(request: Request) -> (Request, Parts) {
    let (parts, body) = request.into_http().into_parts();
    let copy = parts.clone();
    (Request::from_http(laravel::axum::http::Request::from_parts(parts, body)), copy)
}

/// The parts for `share!`, which gets only `&Request`.
#[derive(Clone)]
struct SharedParts(Parts);

/// Runs just before the Inertia middleware and gives its `share!` the request parts.
struct KeepParts;

impl Middleware for KeepParts {
    async fn handle(&self, request: Request, next: Next) -> laravel::Result<Response> {
        let (mut request, parts) = copy_parts(request);
        request.extensions_mut().insert(SharedParts(parts));
        Ok(next.run(request).await)
    }
}

/// The headers of a `Downstream` reply are the full list. A held value that is not text stays.
fn replace_headers(mut response: Response, headers: &str) -> laravel::Result<Response> {
    let headers: Vec<crate::routing::Header> =
        if headers.is_empty() { Vec::new() } else { serde_json::from_str(headers).map_err(|_| laravel::abort(500))? };
    let map = response.headers_mut();
    let binary: Vec<_> = map.iter().filter(|(_, value)| value.to_str().is_err()).map(|(name, value)| (name.clone(), value.clone())).collect();
    map.clear();
    for (name, value) in binary {
        map.append(name, value);
    }
    for header in headers {
        let name = HeaderName::from_bytes(header.name.as_bytes()).map_err(|_| laravel::abort_with(500, "a middleware returned a header name that is not valid"))?;
        let value = HeaderValue::from_str(&header.value).map_err(|_| laravel::abort_with(500, "a middleware returned a header value that is not valid"))?;
        map.append(name, value);
    }
    Ok(response)
}

struct RocInertia {
    group: Group,
    index: u64,
    error_page: Option<String>,
}

impl inertia::Middleware for RocInertia {
    /// The command `test` uses no asset version, so a test with `X-Inertia` does not depend on
    /// local Vite output.
    fn version(&self) -> Option<String> {
        crate::testing::active().then(String::new)
    }

    fn share(&self, request: &Request) -> impl Future<Output = laravel::Result<Props>> + Send {
        let (group, index) = (self.group, self.index);
        let snapshot = snapshot(request);
        let mut context = Context::capture().with_session(request);
        if let Some(SharedParts(parts)) = request.extension::<SharedParts>() {
            context = context.with_parts(parts.clone());
        }
        async move {
            let (reply, _) = context::enter_with(context, move || bridge::middleware::share(group, index, snapshot)).await?;
            let bridge::Reply::Shared(shared) = reply else {
                return Err(reply.into_error());
            };
            let shared: serde_json::Value =
                serde_json::from_str(&shared).map_err(|_| laravel::abort_with(500, "share! did not give JSON"))?;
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

fn counting() -> bool {
    std::env::var("ROC_THREADS").is_ok_and(|value| value == "1")
}

/// The Roc threads that one request holds at the same time. A dispatch function that runs inline adds none.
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
