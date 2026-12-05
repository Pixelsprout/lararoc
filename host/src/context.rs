//! The state that a hosted effect reads on the Roc thread: the Laravel context of the request,
//! the runtime handle, and the open transaction of `DB.transaction!`.

use std::cell::RefCell;

use laravel::db::AnyTransaction;
use tokio::runtime::Handle;

pub struct Context {
    laravel: laravel::context::Context,
    runtime: Handle,
    transaction: Option<AnyTransaction<'static>>,
}

impl Context {
    /// Must run on the request's task, where the Laravel context exists.
    pub fn capture() -> Self {
        Self {
            laravel: laravel::context::Context::current().expect("no Laravel context"),
            runtime: Handle::current(),
            transaction: None,
        }
    }
}

thread_local! {
    static CURRENT: RefCell<Option<Context>> = const { RefCell::new(None) };
}

pub fn on_roc_thread() -> bool {
    CURRENT.with(|current| current.borrow().is_some())
}

/// Nests: an inline entry (a listener, a channel) puts its context on top and gives the outer
/// context back at its end.
pub fn with<T>(context: Context, call: impl FnOnce() -> T) -> T {
    let outer = CURRENT.with(|current| current.replace(Some(context)));
    let result = call();
    // A transaction that is still open here drops, and the framework rolls it back.
    CURRENT.with(|current| current.replace(outer));
    result
}

/// Runs a Roc entry from inside a framework future. On a Roc thread (an effect's `block_on` polls
/// this future) the entry runs inline; elsewhere it takes a blocking-pool thread.
pub async fn enter<T: Send + 'static>(call: impl FnOnce() -> T + Send + 'static) -> laravel::Result<T> {
    let context = Context::capture();
    if on_roc_thread() {
        return Ok(tokio::task::block_in_place(|| with(context, call)));
    }
    tokio::task::spawn_blocking(move || with(context, call)).await.map_err(|_| laravel::abort(500))
}

thread_local! {
    /// The Roc error of the listener that stopped a dispatch, for `Event.dispatch!` on this thread.
    static LISTENER_ERROR: RefCell<Option<crate::bridge::Reply>> = const { RefCell::new(None) };
}

pub fn keep_listener_error(reply: crate::bridge::Reply) {
    LISTENER_ERROR.with(|slot| slot.replace(Some(reply)));
}

pub fn take_listener_error() -> Option<crate::bridge::Reply> {
    LISTENER_ERROR.with(|slot| slot.take())
}

fn parts() -> Result<(laravel::context::Context, Handle, Option<AnyTransaction<'static>>), String> {
    CURRENT
        .with(|current| {
            let mut current = current.borrow_mut();
            let context = current.as_mut()?;
            Some((context.laravel.clone(), context.runtime.clone(), context.transaction.take()))
        })
        .ok_or_else(|| "a hosted effect ran outside a Roc entry".to_string())
}

fn keep(transaction: Option<AnyTransaction<'static>>) {
    CURRENT.with(|current| {
        if let Some(context) = current.borrow_mut().as_mut() {
            context.transaction = transaction;
        }
    });
}

/// Runs an async Laravel call on the Roc thread, inside the request's Laravel context. When
/// `DB.transaction!` is open, the call runs inside `tx.scope`, so each query joins the transaction.
pub fn block_on<T>(future: impl Future<Output = laravel::Result<T>>) -> laravel::Result<T> {
    let (laravel, runtime, transaction) = parts().map_err(|message| laravel::abort_with(500, message))?;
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

pub fn begin() -> Result<(), String> {
    let (laravel, runtime, transaction) = parts()?;
    if transaction.is_some() {
        keep(transaction);
        return Err("a nested DB.transaction! is not supported".into());
    }
    // `db::begin` reads the database manager when it is called, so the call must be inside the scope.
    let begun = runtime.block_on(laravel.scope(async { laravel::db::begin().await }));
    match begun {
        Ok(tx) => {
            keep(Some(tx));
            Ok(())
        }
        Err(error) => Err(error.to_string()),
    }
}

pub fn finish(commit: bool) -> Result<(), String> {
    let (laravel, runtime, transaction) = parts()?;
    let Some(tx) = transaction else {
        return Err("no transaction is open".into());
    };
    runtime
        .block_on(laravel.scope(async move { if commit { tx.commit().await } else { tx.rollback().await } }))
        .map_err(|error| error.to_string())
}
