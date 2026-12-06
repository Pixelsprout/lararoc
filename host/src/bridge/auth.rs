use std::mem::ManuallyDrop;

use super::database::{columns_from_roc, row_to_roc};
use super::{roc_host, take_str};
use crate::roc_platform_abi::{
    self as abi, AnonStruct6ff20c899bbc9eab as RocColumn, HostAuthIdResult, HostAuthIdResultPayload, HostAuthIdResultTag,
    HostAuthUserResult, HostAuthUserResultPayload, HostAuthUserResultTag, RocList, RocStr,
};
use crate::{auth, context, failure};

fn handle(result: laravel::Result<()>) -> u64 {
    match result {
        Ok(()) => failure::NONE,
        Err(error) => failure::keep(error),
    }
}

#[unsafe(no_mangle)]
pub extern "C" fn roc_auth_attempt(email: RocStr, password: RocStr) -> u64 {
    let (email, password) = (take_str(email), take_str(password));
    handle(context::block_on(auth::attempt(email, password)))
}

#[unsafe(no_mangle)]
pub extern "C" fn roc_auth_login(id: i64) -> u64 {
    handle(context::block_on(auth::login(id)))
}

#[unsafe(no_mangle)]
pub extern "C" fn roc_auth_logout() -> u64 {
    handle(context::block_on(auth::logout()))
}

#[unsafe(no_mangle)]
pub extern "C" fn roc_auth_deny() -> u64 {
    failure::keep(auth::deny())
}

#[unsafe(no_mangle)]
pub extern "C" fn roc_auth_id() -> HostAuthIdResult {
    match context::block_on(auth::id()) {
        Ok(id) => HostAuthIdResult { payload: HostAuthIdResultPayload { ok: ManuallyDrop::new(id) }, tag: HostAuthIdResultTag::Ok },
        Err(error) => HostAuthIdResult {
            payload: HostAuthIdResultPayload { err: ManuallyDrop::new(failure::keep(error)) },
            tag: HostAuthIdResultTag::Err,
        },
    }
}

#[unsafe(no_mangle)]
pub extern "C" fn roc_auth_user(table: RocStr, columns: RocList<RocColumn>) -> HostAuthUserResult {
    let table = take_str(table);
    let names: Vec<String> = columns_from_roc(&columns).into_iter().map(|(name, _)| name).collect();
    unsafe { abi::decref_list_of_anon_struct6ff20c899bbc9eab(columns, roc_host()) };
    match context::block_on(auth::user(&table, &names)) {
        Ok(found) => {
            let rows: Vec<_> = found.into_iter().map(row_to_roc).collect();
            // Each row moves into the list, so the shallow copy of `from_slice` makes no second owner.
            let list = unsafe { RocList::from_slice(&rows, roc_host()) };
            HostAuthUserResult { payload: HostAuthUserResultPayload { ok: ManuallyDrop::new(list) }, tag: HostAuthUserResultTag::Ok }
        }
        Err(error) => HostAuthUserResult {
            payload: HostAuthUserResultPayload { err: ManuallyDrop::new(failure::keep(error)) },
            tag: HostAuthUserResultTag::Err,
        },
    }
}
