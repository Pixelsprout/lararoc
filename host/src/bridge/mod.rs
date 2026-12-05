//! The only module that touches Roc. Everything that leaves it is a plain Rust value.
//!
//! `mod.rs` holds the Roc runtime parts. Each subsystem has its own file with its dispatch function
//! and its hosted effects.

pub mod channels;
pub mod config;
pub mod console;
pub mod database;
pub mod describe;
pub mod events;
pub mod fake;
pub mod hash;
pub mod laravel;
pub mod log;
pub mod middleware;
pub mod routing;
pub mod seeder;
pub mod session;
pub mod testing;
pub mod time;
pub mod url;

use std::ffi::c_void;
use std::sync::OnceLock;

use crate::roc_platform_abi::{self as abi, DefaultAllocators, DefaultHandlers, RocHost, RocList, RocStr, make_roc_host};

/// The request fields that a dispatch function reads.
pub struct Snapshot {
    pub method: String,
    pub path: String,
    /// Names in lower case.
    pub headers: Vec<(String, String)>,
    pub params: Vec<(String, String)>,
    pub input: Vec<(String, String)>,
}

/// The kinds match `Reply` in `platform/Reply.roc`.
pub struct Reply {
    pub kind: u8,
    pub status: u16,
    pub a: String,
    pub b: String,
    pub headers: String,
    /// The error of a failure (kind 5).
    pub failure: Option<::laravel::Error>,
}

impl Reply {
    /// The framework error of an `Err` reply (kind 4 or 5).
    pub fn into_error(self) -> ::laravel::Error {
        match self.failure {
            Some(error) => error,
            None if self.kind == 4 => ::laravel::abort(self.status),
            None => ::laravel::Error::msg(self.a),
        }
    }
}

// The default allocators and handlers ignore the host pointer and keep no state, so one
// `RocHost` serves every thread.
struct SharedHost(RocHost);
unsafe impl Send for SharedHost {}
unsafe impl Sync for SharedHost {}

static ROC_HOST: OnceLock<SharedHost> = OnceLock::new();

fn roc_host() -> &'static RocHost {
    &ROC_HOST.get_or_init(|| SharedHost(make_roc_host(core::ptr::null_mut()))).0
}

fn roc_host_ptr() -> *mut RocHost {
    core::ptr::from_ref(roc_host()).cast_mut()
}

pub fn init() {
    roc_host();
}

fn roc_str(value: &str) -> RocStr {
    RocStr::from_str(value, roc_host())
}

/// Copies a Roc string argument and releases it. A hosted effect owns its arguments.
fn take_str(value: RocStr) -> String {
    let text = value.as_str().to_owned();
    unsafe { value.decref(roc_host()) };
    text
}

// A provided function takes ownership of its arguments, so the host does not release them.
fn request(snapshot: &Snapshot) -> abi::Request {
    abi::Request {
        method: roc_str(&snapshot.method),
        path: roc_str(&snapshot.path),
        headers: fields(&snapshot.headers),
        params: fields(&snapshot.params),
        input: fields(&snapshot.input),
    }
}

fn fields(pairs: &[(String, String)]) -> RocList<abi::RequestHeaders> {
    let fields: Vec<abi::RequestHeaders> =
        pairs.iter().map(|(name, value)| abi::RequestHeaders { name: roc_str(name), value: roc_str(value) }).collect();
    // Each field moves into the list, so the shallow copy of `from_slice` makes no second owner.
    unsafe { RocList::from_slice(&fields, roc_host()) }
}

// Must run inside the dispatch function, before `context::with` releases the failure handles.
fn reply(response: &abi::Reply) -> Reply {
    let a = response.a.as_str().to_owned();
    let failure = (response.kind == 5).then(|| crate::failure::take(response.failure, &a));
    Reply {
        kind: response.kind,
        status: response.status,
        a,
        b: response.b.as_str().to_owned(),
        headers: response.headers.as_str().to_owned(),
        failure,
    }
}

#[unsafe(no_mangle)]
pub extern "C" fn roc_alloc(length: usize, alignment: usize) -> *mut c_void {
    DefaultAllocators::roc_alloc(roc_host_ptr(), length, alignment).as_ptr()
}

#[unsafe(no_mangle)]
pub extern "C" fn roc_dealloc(ptr: *mut c_void, alignment: usize) {
    DefaultAllocators::roc_dealloc(roc_host_ptr(), ptr, alignment);
}

#[unsafe(no_mangle)]
pub extern "C" fn roc_realloc(ptr: *mut c_void, new_length: usize, alignment: usize) -> *mut c_void {
    DefaultAllocators::roc_realloc(roc_host_ptr(), ptr, new_length, alignment).as_ptr()
}

#[unsafe(no_mangle)]
pub extern "C" fn roc_dbg(bytes: *const u8, len: usize) {
    DefaultHandlers::roc_dbg(roc_host_ptr(), bytes, len);
}

#[unsafe(no_mangle)]
pub extern "C" fn roc_expect_failed(bytes: *const u8, len: usize) {
    DefaultHandlers::roc_expect_failed(roc_host_ptr(), bytes, len);
}

#[unsafe(no_mangle)]
pub extern "C" fn roc_crashed(bytes: *const u8, len: usize) {
    DefaultHandlers::roc_crashed(roc_host_ptr(), bytes, len);
}

/// The Roc link needs a C `main`. `Application::run()` reads the arguments from the process.
#[unsafe(no_mangle)]
pub extern "C" fn main(_argc: i32, _argv: *const *const std::ffi::c_char) -> i32 {
    match crate::laravel_app::run() {
        code if code == std::process::ExitCode::SUCCESS => 0,
        _ => 1,
    }
}
