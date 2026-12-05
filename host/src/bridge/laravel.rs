use super::roc_str;
use crate::roc_platform_abi::RocStr;

#[unsafe(no_mangle)]
pub extern "C" fn roc_laravel_version() -> RocStr {
    roc_str(laravel::VERSION)
}
