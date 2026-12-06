use super::roc_str;
use crate::roc_platform_abi::RocStr;

#[unsafe(no_mangle)]
pub extern "C" fn roc_fake_name() -> RocStr {
    roc_str(&crate::fake_values::name())
}

#[unsafe(no_mangle)]
pub extern "C" fn roc_fake_email() -> RocStr {
    roc_str(&crate::fake_values::email())
}

#[unsafe(no_mangle)]
pub extern "C" fn roc_fake_unique_email() -> RocStr {
    roc_str(&crate::fake_values::unique_email())
}

#[unsafe(no_mangle)]
pub extern "C" fn roc_fake_sentence() -> RocStr {
    roc_str(&crate::fake_values::sentence())
}

#[unsafe(no_mangle)]
pub extern "C" fn roc_fake_paragraph() -> RocStr {
    roc_str(&crate::fake_values::paragraph())
}
