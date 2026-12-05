use super::{Reply, Snapshot, reply, request};
use crate::roc_platform_abi as abi;

pub fn handle(group: abi::Group, index: u64, snapshot: Snapshot) -> Reply {
    let response = unsafe { abi::roc_handle_owned(group, index, request(&snapshot)) };
    reply(&response)
}
