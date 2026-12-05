use super::{Reply, Snapshot, reply, request};
use crate::roc_platform_abi as abi;

/// group: 0 web, 1 api.
pub fn handle(group: u8, index: u64, snapshot: Snapshot) -> Reply {
    let response = unsafe { abi::roc_handle_owned(group, index, request(&snapshot)) };
    reply(&response)
}
