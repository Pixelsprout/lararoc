//! The framework errors behind `Laravel.Failure`. Roc holds a handle; the host keeps the original
//! error, so the framework renders and reports it as its own. Each dispatch function owns the handles
//! that its effects made, and `context::with` releases them when it ends.

use std::collections::HashMap;
use std::sync::{LazyLock, Mutex, MutexGuard, PoisonError};

use crate::context;

/// Handle 0 is no handle: Roc made the failure from a message.
pub const NONE: u64 = 0;

struct Store {
    next: u64,
    errors: HashMap<u64, laravel::Error>,
}

static STORE: LazyLock<Mutex<Store>> = LazyLock::new(|| Mutex::new(Store { next: 1, errors: HashMap::new() }));

fn store() -> MutexGuard<'static, Store> {
    STORE.lock().unwrap_or_else(PoisonError::into_inner)
}

/// Keeps the error for the current dispatch function and returns its handle.
pub fn keep(error: laravel::Error) -> u64 {
    let handle = {
        let mut store = store();
        let handle = store.next;
        store.next += 1;
        store.errors.insert(handle, error);
        handle
    };
    if context::own_failure(handle) {
        handle
    } else {
        store().errors.remove(&handle);
        NONE
    }
}

/// The error of a failure that leaves Roc. A Roc-made failure becomes `Error::msg`.
pub fn take(handle: u64, message: &str) -> laravel::Error {
    store().errors.remove(&handle).unwrap_or_else(|| laravel::Error::msg(message.to_owned()))
}

pub fn release(handles: &[u64]) {
    let mut store = store();
    for handle in handles {
        store.errors.remove(handle);
    }
}

pub fn live() -> usize {
    store().errors.len()
}
