//! The only module that touches Roc. Everything that leaves it is a plain Rust value.
//!
//! `mod.rs` holds the Roc runtime parts. Each subsystem has its own file with its dispatch function
//! and its hosted effects.

pub mod auth;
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
pub mod pagination;
pub mod request;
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

/// The reply of a dispatch function, decoded from `Reply` in `platform/Reply.roc`.
pub enum Reply {
    Done,
    /// `headers` is a JSON list of `{ name, value }`, or empty. `page_flash` is a JSON list of
    /// `{ key, value }` with `value` as JSON text, or empty.
    Json { status: u16, body: String, headers: String, page_flash: String },
    Inertia { status: u16, component: String, props: String, headers: String, page_flash: String },
    Asset { status: u16, path: String, headers: String, page_flash: String },
    Bytes { status: u16, body: Vec<u8>, headers: String, page_flash: String },
    Text { status: u16, text: String, headers: String, page_flash: String },
    Redirect { status: u16, target: Target, headers: String, page_flash: String },
    /// The response of `next.run!`, with the status and the full header list of the middleware.
    Downstream { status: u16, headers: String },
    Shared(String),
    Decision(bool),
    /// The token guard found the user with this id.
    UserId(i64),
    /// The token guard found no user.
    Guest,
    Abort(u16),
    Failure(::laravel::Error),
}

impl Reply {
    /// The page flash of a reply that renders or redirects.
    pub fn page_flash(&self) -> Option<&str> {
        match self {
            Reply::Json { page_flash, .. }
            | Reply::Inertia { page_flash, .. }
            | Reply::Asset { page_flash, .. }
            | Reply::Bytes { page_flash, .. }
            | Reply::Text { page_flash, .. }
            | Reply::Redirect { page_flash, .. } => Some(page_flash),
            _ => None,
        }
    }
}

pub enum Target {
    Path(String),
    /// `params` is the JSON object of `Redirect.route`.
    Route { name: String, params: String },
    /// `Redirect.intended`: the page that `Authenticate` kept, else the route.
    Intended { name: String, params: String },
}

impl Reply {
    /// The framework error of an `Abort` or a `Failure`. Any other reply is a platform fault here.
    pub fn into_error(self) -> ::laravel::Error {
        match self {
            Self::Abort(status) => ::laravel::abort(status),
            Self::Failure(error) => error,
            other => ::laravel::Error::msg(format!("the dispatch function gave an unexpected {} reply", other.name())),
        }
    }

    fn name(&self) -> &'static str {
        match self {
            Self::Done => "Done",
            Self::Json { .. } => "Json",
            Self::Inertia { .. } => "Inertia",
            Self::Asset { .. } => "Asset",
            Self::Bytes { .. } => "Bytes",
            Self::Text { .. } => "Text",
            Self::Redirect { .. } => "Redirect",
            Self::Downstream { .. } => "Downstream",
            Self::Shared(_) => "Shared",
            Self::Decision(_) => "Decision",
            Self::UserId(_) => "UserId",
            Self::Guest => "Guest",
            Self::Abort(_) => "Abort",
            Self::Failure(_) => "Failure",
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

/// Moves the items into a new Roc list. Each item moves, so the shallow copy of `from_slice`
/// makes no second owner.
fn list_to_roc<T: Copy>(items: &[T]) -> RocList<T> {
    unsafe { RocList::from_slice(items, roc_host()) }
}

/// A glue `Try` result. `$ok` builds the `ok` payload from the value, and an error becomes the
/// handle of a kept failure.
macro_rules! try_to_roc {
    ($result:expr, $result_type:ident, $payload:ident, $tag:ident, |$value:pat_param| $ok:expr) => {
        match $result {
            Ok($value) => $result_type { payload: $payload { ok: $ok }, tag: $tag::Ok },
            Err(error) => $result_type {
                payload: $payload { err: ::std::mem::ManuallyDrop::new($crate::failure::keep(error)) },
                tag: $tag::Err,
            },
        }
    };
}
use try_to_roc;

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
    list_to_roc(&fields)
}

fn text(value: &RocStr) -> String {
    value.as_str().to_owned()
}

// Must run inside the dispatch function, before `context::with` releases the failure handles.
fn reply(response: &abi::Reply) -> Reply {
    use abi::ReplyTag as Tag;
    unsafe {
        match response.tag {
            Tag::Done => Reply::Done,
            Tag::Asset => {
                let asset = response.borrow_payload_asset_unchecked();
                Reply::Asset {
                    status: asset.status,
                    path: text(&asset.path),
                    headers: text(&asset.headers),
                    page_flash: text(&asset.page_flash),
                }
            }
            Tag::Bytes => {
                let bytes = response.borrow_payload_bytes_unchecked();
                Reply::Bytes {
                    status: bytes.status,
                    body: bytes.body.as_slice().to_vec(),
                    headers: text(&bytes.headers),
                    page_flash: text(&bytes.page_flash),
                }
            }
            Tag::Json => {
                let json = response.borrow_payload_json_unchecked();
                Reply::Json { status: json.status, body: text(&json.body), headers: text(&json.headers), page_flash: text(&json.page_flash) }
            }
            Tag::Inertia => {
                let page = response.borrow_payload_inertia_unchecked();
                Reply::Inertia {
                    status: page.status,
                    component: text(&page.component),
                    props: text(&page.props),
                    headers: text(&page.headers),
                    page_flash: text(&page.page_flash),
                }
            }
            Tag::Text => {
                let body = response.borrow_payload_text_unchecked();
                Reply::Text { status: body.status, text: text(&body.text), headers: text(&body.headers), page_flash: text(&body.page_flash) }
            }
            Tag::RedirectPath => {
                let redirect = response.borrow_payload_redirect_path_unchecked();
                let target = Target::Path(text(&redirect.path));
                Reply::Redirect { status: redirect.status, target, headers: text(&redirect.headers), page_flash: text(&redirect.page_flash) }
            }
            Tag::RedirectRoute => {
                let redirect = response.borrow_payload_redirect_route_unchecked();
                let target = Target::Route { name: text(&redirect.name), params: text(&redirect.params) };
                Reply::Redirect { status: redirect.status, target, headers: text(&redirect.headers), page_flash: text(&redirect.page_flash) }
            }
            Tag::RedirectIntended => {
                let redirect = response.borrow_payload_redirect_intended_unchecked();
                let target = Target::Intended { name: text(&redirect.name), params: text(&redirect.params) };
                Reply::Redirect { status: redirect.status, target, headers: text(&redirect.headers), page_flash: text(&redirect.page_flash) }
            }
            Tag::Downstream => {
                let downstream = response.borrow_payload_downstream_unchecked();
                Reply::Downstream { status: downstream.status, headers: text(&downstream.headers) }
            }
            Tag::Shared => Reply::Shared(text(response.borrow_payload_shared_unchecked())),
            Tag::Decision => Reply::Decision(*response.borrow_payload_decision_unchecked()),
            Tag::UserId => Reply::UserId(*response.borrow_payload_user_id_unchecked()),
            Tag::Guest => Reply::Guest,
            Tag::Abort => Reply::Abort(*response.borrow_payload_abort_unchecked()),
            Tag::Failure => {
                let failure = response.borrow_payload_failure_unchecked();
                Reply::Failure(crate::failure::take(failure.handle, failure.message.as_str()))
            }
        }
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

/// The Roc link needs a C `main`. A host test binary has the `main` of the test harness.
#[cfg(not(test))]
#[unsafe(no_mangle)]
pub extern "C" fn main(argc: i32, argv: *const *const std::ffi::c_char) -> i32 {
    // SAFETY: the C runtime passes `argc` valid strings in `argv`.
    unsafe { crate::args::save(argc, argv) };
    match crate::laravel_app::run() {
        code if code == std::process::ExitCode::SUCCESS => 0,
        _ => 1,
    }
}
