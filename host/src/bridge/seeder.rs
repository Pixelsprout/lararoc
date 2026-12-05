use super::{Reply, reply};
use crate::roc_platform_abi as abi;

pub fn seed() -> Reply {
    let response = unsafe { abi::roc_seed_owned() };
    reply(&response)
}
