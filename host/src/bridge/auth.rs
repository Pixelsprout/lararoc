use std::mem::ManuallyDrop;

use super::database::{columns_from_roc, row_to_roc};
use super::{Reply, Snapshot, list_to_roc, reply, request, roc_host, take_str, try_to_roc};
use crate::roc_platform_abi::{
    self as abi, AnonStruct6ff20c899bbc9eab as RocColumn, HostAuthCheckResult, HostAuthCheckResultPayload,
    HostAuthCheckResultTag, HostAuthIdResult, HostAuthIdResultPayload, HostAuthIdResultTag, HostAuthUserResult,
    HostAuthUserResultPayload, HostAuthUserResultTag, RocList, RocStr,
};
use crate::{auth, context, failure};

/// Runs the app's token guard for the request.
pub fn guard(snapshot: Snapshot) -> Reply {
    let response = unsafe { abi::roc_guard_owned(request(&snapshot)) };
    reply(&response)
}

/// 0, or the handle of the kept failure.
fn failure_handle(result: laravel::Result<()>) -> u64 {
    match result {
        Ok(()) => failure::NONE,
        Err(error) => failure::keep(error),
    }
}

#[unsafe(no_mangle)]
pub extern "C" fn roc_auth_attempt(email: RocStr, password: RocStr) -> u64 {
    let (email, password) = (take_str(email), take_str(password));
    failure_handle(context::block_on(auth::attempt(email, password)))
}

#[unsafe(no_mangle)]
pub extern "C" fn roc_auth_login(id: i64) -> u64 {
    failure_handle(context::block_on(auth::login(id)))
}

#[unsafe(no_mangle)]
pub extern "C" fn roc_auth_logout() -> u64 {
    failure_handle(context::block_on(auth::logout()))
}

#[unsafe(no_mangle)]
pub extern "C" fn roc_auth_deny() -> u64 {
    failure::keep(auth::deny())
}

#[unsafe(no_mangle)]
pub extern "C" fn roc_auth_id() -> HostAuthIdResult {
    try_to_roc!(context::block_on(auth::id()), HostAuthIdResult, HostAuthIdResultPayload, HostAuthIdResultTag, |id| {
        ManuallyDrop::new(id)
    })
}

#[unsafe(no_mangle)]
pub extern "C" fn roc_auth_check() -> HostAuthCheckResult {
    try_to_roc!(
        context::block_on(auth::check()),
        HostAuthCheckResult,
        HostAuthCheckResultPayload,
        HostAuthCheckResultTag,
        |logged_in| ManuallyDrop::new(logged_in)
    )
}

#[unsafe(no_mangle)]
pub extern "C" fn roc_auth_user(table: RocStr, columns: RocList<RocColumn>) -> HostAuthUserResult {
    let table = take_str(table);
    let names: Vec<String> = columns_from_roc(&columns).into_iter().map(|(name, _)| name).collect();
    unsafe { abi::decref_list_of_anon_struct6ff20c899bbc9eab(columns, roc_host()) };
    try_to_roc!(context::block_on(auth::user(&table, &names)), HostAuthUserResult, HostAuthUserResultPayload, HostAuthUserResultTag, |found| {
        let rows: Vec<_> = found.into_iter().map(row_to_roc).collect();
        ManuallyDrop::new(list_to_roc(&rows))
    })
}
