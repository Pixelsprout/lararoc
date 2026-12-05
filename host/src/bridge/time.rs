use crate::context;
use crate::roc_platform_abi as abi;

#[unsafe(no_mangle)]
pub extern "C" fn roc_time_now() -> abi::AnonStruct1b1e6a6e86dde882 {
    // `laravel::now()` reads the Laravel context, so it runs inside the captured context.
    let nanos = context::block_on(async { Ok(laravel::now().timestamp().as_nanosecond()) }).unwrap_or(0);
    abi::AnonStruct1b1e6a6e86dde882 {
        seconds: nanos.div_euclid(1_000_000_000) as i64,
        nanos: nanos.rem_euclid(1_000_000_000) as u32,
    }
}
