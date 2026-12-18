//! The state that a hosted effect reads on the Roc thread: the Laravel context of the request,
//! the runtime handle, the open transaction of `DB.transaction!`, and the failure handles of the dispatch function.

use std::cell::RefCell;
use std::sync::{Arc, LazyLock};

use laravel::axum::body::{Body, Bytes, to_bytes};
use laravel::db::Transaction;
use laravel::axum::http::request::Parts;
use laravel::http::{Next, Request, Response};
use laravel::session::Session;
use tokio::runtime::Handle;
use tokio::sync::Semaphore;

use crate::middleware::Threads;

pub struct Context {
    laravel: laravel::context::Context,
    runtime: Handle,
    transaction: Option<Transaction<'static>>,
    /// `SessionInternals::of` is not public, so each dispatch function carries the request's session.
    session: Option<Session>,
    body: Option<Bytes>,
    next: Option<(Request, Next)>,
    /// The request parts, for the `Auth` effects. None outside a route handler, a middleware, or `share!`.
    parts: Option<Parts>,
    /// The transformed input of the request, for `Request.validate!`. None outside a handler or a middleware.
    input: Option<serde_json::Map<String, serde_json::Value>>,
    /// The response of `next.run!`, which the middleware dispatch function returns to the framework.
    held: Option<Response>,
    threads: Option<Arc<Threads>>,
    failures: Vec<u64>,
}

impl Context {
    /// Must run on the request's task, where the Laravel context exists. A dispatch function that runs
    /// inline keeps the session, the request parts, and the thread count of the dispatch function below it.
    pub fn capture() -> Self {
        let (session, parts, threads) = CURRENT
            .with(|current| {
                current.borrow().as_ref().map(|outer| (outer.session.clone(), outer.parts.clone(), outer.threads.clone()))
            })
            .unwrap_or_else(|| (None, None, crate::middleware::threads()));
        Self {
            laravel: laravel::context::Context::current().expect("no Laravel context"),
            runtime: Handle::current(),
            transaction: None,
            session,
            parts,
            body: None,
            next: None,
            input: None,
            held: None,
            threads,
            failures: Vec::new(),
        }
    }

    pub fn with_session(mut self, request: &Request) -> Self {
        if let Some(session) = request.extension::<Session>() {
            self.session = Some(session.clone());
        }
        self
    }

    pub fn with_body(mut self, bytes: Bytes) -> Self {
        self.body = Some(bytes);
        self
    }

    pub fn with_parts(mut self, parts: Parts) -> Self {
        self.parts = Some(parts);
        self
    }

    pub fn with_input(mut self, input: serde_json::Map<String, serde_json::Value>) -> Self {
        self.input = Some(input);
        self
    }

    pub fn with_next(mut self, request: Request, next: Next) -> Self {
        self.next = Some((request, next));
        self
    }
}

thread_local! {
    static CURRENT: RefCell<Option<Context>> = const { RefCell::new(None) };
}

pub fn on_roc_thread() -> bool {
    CURRENT.with(|current| current.borrow().is_some())
}

/// Nests: a dispatch function that runs inline (a listener, a channel) puts its context on top
/// and gives the outer context back at its end.
pub fn with<T>(context: Context, call: impl FnOnce() -> T) -> T {
    with_held(context, call).0
}

/// As `with`, and gives back the response that `next.run!` left in the context.
pub fn with_held<T>(context: Context, call: impl FnOnce() -> T) -> (T, Option<Response>) {
    let threads = context.threads.clone();
    let outer = CURRENT.with(|current| current.replace(Some(context)));
    let new_thread = outer.is_none();
    if new_thread && let Some(threads) = &threads {
        threads.enter();
    }
    let result = call();
    if new_thread && let Some(threads) = &threads {
        threads.leave();
    }
    // A transaction that is still open here drops, and the framework rolls it back.
    let inner = CURRENT.with(|current| current.replace(outer));
    // `bridge::reply` took the failure that left Roc, so the rest are unreachable.
    let held = inner.and_then(|inner| {
        crate::failure::release(&inner.failures);
        inner.held
    });
    (result, held)
}

/// Gives the handle to the current dispatch function. False outside one.
pub fn own_failure(handle: u64) -> bool {
    CURRENT.with(|current| match current.borrow_mut().as_mut() {
        Some(context) => {
            context.failures.push(handle);
            true
        }
        None => false,
    })
}

/// Runs a dispatch function from inside a framework future. On a Roc thread (an effect's
/// `block_on` polls this future) it runs inline; elsewhere it takes a blocking-pool thread.
pub async fn enter<T: Send + 'static>(call: impl FnOnce() -> T + Send + 'static) -> laravel::Result<T> {
    Ok(enter_with(Context::capture(), call).await?.0)
}

/// As `enter`, with a context that the caller captured, such as one with the request's session.
pub async fn enter_with<T: Send + 'static>(
    context: Context,
    call: impl FnOnce() -> T + Send + 'static,
) -> laravel::Result<(T, Option<Response>)> {
    if on_roc_thread() {
        return Ok(tokio::task::block_in_place(|| with_held(context, call)));
    }
    // After a short database stall, an unbounded pool fills to 512 threads: on one core, a 3-second
    // stall then failed requests and took 1.5 GiB, where 8 threads failed none. A waiting request
    // stays a future, and a dropped one never runs. The thread holds the permit, because a dropped
    // request does not stop its thread.
    let permit = Arc::clone(&ROC_THREADS).acquire_owned().await.map_err(|_| laravel::abort(500))?;
    tokio::task::spawn_blocking(move || {
        let _permit = permit;
        with_held(context, call)
    })
    .await
    .map_err(|_| laravel::abort(500))
}

static ROC_THREADS: LazyLock<Arc<Semaphore>> = LazyLock::new(|| {
    let cores = std::thread::available_parallelism().map_or(1, usize::from);
    let limit = std::env::var("ROC_MAX_THREADS").ok().and_then(|value| value.parse().ok()).unwrap_or(8 * cores);
    Arc::new(Semaphore::new(limit))
});

pub fn session() -> Option<Session> {
    CURRENT.with(|current| current.borrow().as_ref().and_then(|context| context.session.clone()))
}

pub fn request_parts() -> Option<Parts> {
    CURRENT.with(|current| current.borrow().as_ref().and_then(|context| context.parts.clone()))
}

pub fn input() -> Option<serde_json::Map<String, serde_json::Value>> {
    CURRENT.with(|current| current.borrow().as_ref().and_then(|context| context.input.clone()))
}

// Laravel replays only non-multipart bodies after load_input has enforced the request limits.
pub async fn replay(body: Body) -> laravel::Result<Bytes> {
    to_bytes(body, usize::MAX).await.map_err(|_| laravel::abort(400))
}

pub fn request_bytes() -> laravel::Result<Bytes> {
    let parts = request_parts().ok_or_else(|| laravel::Error::msg("bytes! needs a request"))?;
    if parts.headers.get("content-type").and_then(|v| v.to_str().ok())
        .is_some_and(|v| v.split(';').next().unwrap_or_default().trim().eq_ignore_ascii_case("multipart/form-data")) {
        return Err(laravel::abort(415));
    }
    if let Some(bytes) = CURRENT.with(|c| c.borrow().as_ref()?.body.clone()) {
        return Ok(bytes);
    }
    let (mut request, next) = CURRENT.with(|c| c.borrow_mut().as_mut()?.next.take())
        .ok_or_else(|| laravel::Error::msg("read bytes! before next.run!"))?;
    block_on(request.load_input())?;
    let (parts, body) = request.into_http().into_parts();
    let bytes = block_on(replay(body))?;
    let request = Request::from_http(laravel::axum::http::Request::from_parts(parts, Body::empty()));
    CURRENT.with(|c| {
        let mut current = c.borrow_mut();
        let context = current.as_mut().unwrap();
        context.body = Some(bytes.clone());
        context.next = Some((request, next));
    });
    Ok(bytes)
}

/// `next.run!`: runs the rest of the pipeline once and keeps its response in the context.
pub fn run_next() -> Option<u16> {
    let (request, next) = CURRENT.with(|current| current.borrow_mut().as_mut().and_then(|context| context.next.take()))?;
    let response = block_on(async move { Ok(next.run(request).await) }).ok()?;
    let status = response.status().as_u16();
    CURRENT.with(|current| {
        if let Some(context) = current.borrow_mut().as_mut() {
            context.held = Some(response);
        }
    });
    Some(status)
}

/// The headers of the response that `next.run!` left in the context. A value that is not text
/// stays out, and the host keeps it on the response.
pub fn held_headers() -> Vec<(String, String)> {
    CURRENT.with(|current| {
        current.borrow().as_ref().and_then(|context| context.held.as_ref()).map(|response| text_headers(response)).unwrap_or_default()
    })
}

pub fn text_headers(response: &Response) -> Vec<(String, String)> {
    response
        .headers()
        .iter()
        .filter_map(|(name, value)| Some((name.as_str().to_owned(), value.to_str().ok()?.to_owned())))
        .collect()
}

thread_local! {
    /// The `Abort` status of the listener that stopped a dispatch, for `Event.dispatch!` on this thread.
    static LISTENER_ABORT: RefCell<Option<u16>> = const { RefCell::new(None) };
}

pub fn keep_listener_abort(status: u16) {
    LISTENER_ABORT.with(|slot| slot.replace(Some(status)));
}

pub fn take_listener_abort() -> Option<u16> {
    LISTENER_ABORT.with(|slot| slot.take())
}

fn parts() -> Result<(laravel::context::Context, Handle, Option<Transaction<'static>>), String> {
    CURRENT
        .with(|current| {
            let mut current = current.borrow_mut();
            let context = current.as_mut()?;
            Some((context.laravel.clone(), context.runtime.clone(), context.transaction.take()))
        })
        .ok_or_else(|| "a hosted effect ran outside a dispatch function".to_string())
}

fn keep(transaction: Option<Transaction<'static>>) {
    CURRENT.with(|current| {
        if let Some(context) = current.borrow_mut().as_mut() {
            context.transaction = transaction;
        }
    });
}

/// Runs an async Laravel call on the Roc thread, inside the request's Laravel context. When
/// `DB.transaction!` is open, the call runs inside `tx.scope`, so each query joins the transaction.
pub fn block_on<T>(future: impl Future<Output = laravel::Result<T>>) -> laravel::Result<T> {
    let (laravel, runtime, transaction) = parts().map_err(laravel::Error::msg)?;
    let (result, transaction) = runtime.block_on(laravel.scope(async move {
        match transaction {
            Some(mut tx) => {
                let result = tx.scope(async |_| future.await).await;
                (result, Some(tx))
            }
            None => (future.await, None),
        }
    }));
    keep(transaction);
    result
}

pub fn begin() -> laravel::Result<()> {
    let (laravel, runtime, transaction) = parts().map_err(laravel::Error::msg)?;
    if transaction.is_some() {
        keep(transaction);
        return Err(laravel::Error::msg("a nested DB.transaction! is not supported"));
    }
    // `db::begin` reads the database manager when it is called, so the call must be inside the scope.
    let begun = runtime.block_on(laravel.scope(async { laravel::db::begin().await }));
    keep(Some(begun?));
    Ok(())
}

pub fn finish(commit: bool) -> laravel::Result<()> {
    let (laravel, runtime, transaction) = parts().map_err(laravel::Error::msg)?;
    let Some(tx) = transaction else {
        return Err(laravel::Error::msg("no transaction is open"));
    };
    runtime.block_on(laravel.scope(async move {
        let finished = if commit { tx.commit().await } else { tx.rollback().await };
        if !commit || finished.is_err() {
            crate::bound::forget_all().await;
        }
        finished
    }))
}
