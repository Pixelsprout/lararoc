use std::mem::ManuallyDrop;

use super::{roc_str, take_str};
use crate::{context, failure};
use crate::roc_platform_abi::{HostHashMakeResult, HostHashMakeResultPayload, HostHashMakeResultTag, RocStr};

#[unsafe(no_mangle)]
pub extern "C" fn roc_hash_make(plain: RocStr) -> HostHashMakeResult {
    let password = take_str(plain);
    match context::block_on(laravel::hash::make(password)) {
        Ok(hash) => HostHashMakeResult {
            payload: HostHashMakeResultPayload { ok: ManuallyDrop::new(roc_str(hash.as_str())) },
            tag: HostHashMakeResultTag::Ok,
        },
        Err(error) => HostHashMakeResult {
            payload: HostHashMakeResultPayload { err: ManuallyDrop::new(failure::keep(error)) },
            tag: HostHashMakeResultTag::Err,
        },
    }
}
