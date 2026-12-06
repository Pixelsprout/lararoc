use super::{Reply, reply};
use crate::roc_platform_abi as abi;

pub fn seed() -> Reply {
    let response = unsafe { abi::roc_seed_owned() };
    reply(&response)
}

// The seeder `inventory` record keeps `seed` in a host test binary, and that binary links no Roc app.
#[cfg(test)]
#[unsafe(no_mangle)]
extern "C" fn roc_seed() -> abi::Reply {
    unreachable!("a host test does not run the seeder")
}
