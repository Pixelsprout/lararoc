use super::{Reply, Snapshot, reply, request};
use crate::context;
use crate::roc_platform_abi::{self as abi, RocList};

/// group: 0 global, 1 web, 2 api.
pub fn handle(group: u8, index: u64, snapshot: Snapshot) -> Reply {
    let response = unsafe { abi::roc_middleware_owned(group, index, request(&snapshot)) };
    reply(&response)
}

pub fn share(group: u8, index: u64, snapshot: Snapshot) -> Reply {
    let response = unsafe { abi::roc_share_owned(group, index, request(&snapshot)) };
    reply(&response)
}

#[unsafe(no_mangle)]
pub extern "C" fn roc_middleware_headers() -> RocList<abi::RequestHeaders> {
    super::fields(&context::held_headers())
}

/// A second `next.run!` in one middleware gets a 500.
#[unsafe(no_mangle)]
pub extern "C" fn roc_middleware_next() -> u16 {
    context::run_next().unwrap_or(500)
}
