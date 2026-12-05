//! The state that a hosted effect reads on the Roc thread: the Laravel context of the request,
//! the runtime handle, the open transaction of `DB.transaction!`, and the failure handles of the entry.

use std::cell::RefCell;

use laravel::db::AnyTransaction;
use tokio::runtime::Handle;

pub struct Context {
    laravel: laravel::context::Context,
    runtime: Handle,
    transaction: Option<AnyTransaction<'static>>,
    failures: Vec<u64>,
}

impl Context {
    /// Must run on the request's task, where the Laravel context exists.
    pub fn capture() -> Self {
        Self {
            laravel: laravel::context::Context::current().expect("no Laravel context"),
            runtime: Handle::current(),
            transaction: None,
            failures: Vec::new(),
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
    let inner = CURRENT.with(|current| current.replace(outer));
    // `bridge::reply` took the failure that left Roc, so the rest are unreachable.
    if let Some(inner) = inner {
        crate::failure::release(&inner.failures);
    }
    result
}

/// Gives the handle to the current entry. False outside a Roc entry.
pub fn own_failure(handle: u64) -> bool {
    CURRENT.with(|current| match current.borrow_mut().as_mut() {
        Some(context) => {
            context.failures.push(handle);
            true
        }
        None => false,
    })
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
    /// The `Abort` status of the listener that stopped a dispatch, for `Event.dispatch!` on this thread.
    static LISTENER_ABORT: RefCell<Option<u16>> = const { RefCell::new(None) };
}

pub fn keep_listener_abort(status: u16) {
    LISTENER_ABORT.with(|slot| slot.replace(Some(status)));
}

pub fn take_listener_abort() -> Option<u16> {
    LISTENER_ABORT.with(|slot| slot.take())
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
    runtime.block_on(laravel.scope(async move { if commit { tx.commit().await } else { tx.rollback().await } }))
}
