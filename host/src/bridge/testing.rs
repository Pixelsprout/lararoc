use super::{Reply, reply, take_str};
use crate::roc_platform_abi::{self as abi, RocStr};

pub fn run_test(index: u64) -> Reply {
    let response = unsafe { abi::roc_run_test_owned(index) };
    reply(&response)
}

#[unsafe(no_mangle)]
pub extern "C" fn roc_test_get(path: RocStr) -> u64 {
    crate::testing::get(take_str(path))
}

#[unsafe(no_mangle)]
pub extern "C" fn roc_test_assert(id: u64, kind: u8, value: RocStr) {
    crate::testing::assert(id, kind, &take_str(value));
}
