use std::mem::ManuallyDrop;

use super::{roc_str, take_str, try_to_roc};
use crate::context;
use crate::roc_platform_abi::{HostHashMakeResult, HostHashMakeResultPayload, HostHashMakeResultTag, RocStr};

#[unsafe(no_mangle)]
pub extern "C" fn roc_hash_make(plain: RocStr) -> HostHashMakeResult {
    let password = take_str(plain);
    try_to_roc!(context::block_on(laravel::hash::make(password)), HostHashMakeResult, HostHashMakeResultPayload, HostHashMakeResultTag, |hash| {
        ManuallyDrop::new(roc_str(hash.as_str()))
    })
}
