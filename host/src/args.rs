use std::ffi::{CStr, OsString, c_char};
use std::sync::OnceLock;

// On musl, Rust fills `std::env::args` only when Rust owns `main`. Roc owns `main`, so the
// host keeps the `argv` that `main` received.
static ARGS: OnceLock<Vec<OsString>> = OnceLock::new();

/// # Safety
/// `argv` must hold `argc` valid C strings.
#[cfg_attr(test, allow(dead_code))]
pub unsafe fn save(argc: i32, argv: *const *const c_char) {
    let args = (0..usize::try_from(argc).unwrap_or(0))
        .map(|index| {
            // SAFETY: the caller promises `argc` valid strings.
            let arg = unsafe { CStr::from_ptr(*argv.add(index)) };
            os_string(arg)
        })
        .collect();
    let _ = ARGS.set(args);
}

/// The process arguments, program name first. A host test reads `std::env::args`.
pub fn all() -> Vec<OsString> {
    ARGS.get().cloned().unwrap_or_else(|| std::env::args_os().collect())
}

#[cfg(unix)]
fn os_string(arg: &CStr) -> OsString {
    use std::os::unix::ffi::OsStrExt as _;
    std::ffi::OsStr::from_bytes(arg.to_bytes()).to_owned()
}

#[cfg(not(unix))]
fn os_string(arg: &CStr) -> OsString {
    OsString::from(arg.to_string_lossy().into_owned())
}
