use super::{Reply, Snapshot, reply, request};
use crate::roc_platform_abi as abi;

pub fn authorize(index: u64, snapshot: Snapshot) -> Reply {
    let response = unsafe { abi::roc_authorize_owned(index, request(&snapshot)) };
    reply(&response)
}
