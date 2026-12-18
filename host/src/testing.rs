//! The host command `test`. Each feature test of the Application runs in a new Laravel
//! application on a migrated test database, and each failed assertion is recorded, not thrown.

use std::any::Any;
use std::cell::Cell;
use std::panic::{self, AssertUnwindSafe};
use std::path::Path;
use std::process::ExitCode;
use std::sync::atomic::{AtomicBool, AtomicU64, Ordering::Relaxed};
use std::sync::{Arc, Mutex, MutexGuard, PoisonError};
use std::time::{Duration, Instant};

use laravel::Application;
use laravel::testing::{InteractsWithDatabase, MakesHttpRequests, TestResponse};
use tokio::runtime::Runtime;

use crate::bridge::{self, Reply, describe::{AppDescription, TestDescription}};
use crate::context;

struct Slot {
    request: String,
    response: TestResponse,
    read: bool,
}

struct Running {
    application: Application,
    responses: Vec<Slot>,
    failures: Vec<String>,
    /// Each expected count of `Test.expects_database_query_count!`, and the queries since its call.
    query_counts: Vec<(u64, Arc<AtomicU64>)>,
}

static RUNNING: Mutex<Option<Running>> = Mutex::new(None);

/// Set for the whole command `test`, also between tests.
static ACTIVE: AtomicBool = AtomicBool::new(false);

pub fn active() -> bool {
    ACTIVE.load(Relaxed)
}

thread_local! {
    static QUIET: Cell<bool> = const { Cell::new(false) };
}

fn running() -> MutexGuard<'static, Option<Running>> {
    RUNNING.lock().unwrap_or_else(PoisonError::into_inner)
}

/// Must run before the first application, so the framework's hook wraps this one.
fn install_quiet_hook() {
    let previous = panic::take_hook();
    panic::set_hook(Box::new(move |info| {
        if !QUIET.get() {
            previous(info);
        }
    }));
}

fn quietly<T>(call: impl FnOnce() -> T) -> Result<T, String> {
    QUIET.set(true);
    let result = panic::catch_unwind(AssertUnwindSafe(call));
    QUIET.set(false);
    result.map_err(message)
}

fn message(payload: Box<dyn Any + Send>) -> String {
    match payload.downcast::<String>() {
        Ok(text) => *text,
        Err(payload) => payload.downcast_ref::<&str>().map_or_else(|| "a panic with no message".into(), |text| (*text).to_owned()),
    }
}

/// The process environment wins, then `.env.testing`, then `.env`, as `for_testing` reads them.
fn app_env(base: &Path) -> Option<String> {
    if let Ok(value) = std::env::var("APP_ENV") {
        return Some(value);
    }
    [".env.testing", ".env"].iter().find_map(|file| {
        let text = std::fs::read_to_string(base.join(file)).ok()?;
        text.lines()
            .filter_map(|line| line.trim().strip_prefix("APP_ENV="))
            .last()
            .map(|value| value.trim().trim_matches('"').to_owned())
    })
}

pub fn run(description: AppDescription) -> ExitCode {
    let base = std::env::current_dir().expect("no working directory");
    match app_env(&base).as_deref() {
        Some("testing") => {}
        other => {
            eprintln!(
                "The command `test` runs only when APP_ENV is `testing`; it is `{}`. Set APP_ENV=testing in .env.testing or in the environment.",
                other.unwrap_or("unset")
            );
            return ExitCode::FAILURE;
        }
    }
    install_quiet_hook();
    ACTIVE.store(true, Relaxed);
    let runtime = tokio::runtime::Builder::new_multi_thread().enable_all().build().expect("no test runtime");

    let started = Instant::now();
    let mut failed = 0;
    let tests = description.tests.clone();
    for (index, test) in tests.iter().enumerate() {
        let name = &test.name;
        let test_started = Instant::now();
        let failures = run_one(&runtime, &base, &description, index as u64, test);
        let took = millis(test_started.elapsed());
        if failures.is_empty() {
            println!("PASS  {name}  ({took})");
        } else {
            failed += 1;
            println!("FAIL  {name}  ({took})");
            for failure in failures {
                for (number, line) in failure.lines().enumerate() {
                    println!("{}{line}", if number == 0 { "      - " } else { "        " });
                }
            }
        }
    }
    println!(
        "\nTests: {failed} failed, {} passed, {} total ({})",
        tests.len() - failed,
        tests.len(),
        millis(started.elapsed())
    );
    if failed == 0 { ExitCode::SUCCESS } else { ExitCode::FAILURE }
}

fn millis(duration: Duration) -> String {
    format!("{} ms", duration.as_millis())
}

fn run_one(runtime: &Runtime, base: &Path, description: &AppDescription, index: u64, test: &TestDescription) -> Vec<String> {
    let name = test.name.as_str();
    let env = test.env.iter().map(|pair| (pair.name.clone(), pair.value.clone()));
    let built = quietly(|| {
        crate::laravel_app::configure(description.clone()).for_testing(base).with_envs(env).refresh_database().create()
    });
    let application = match built {
        Ok(application) => application,
        Err(message) => return vec![format!("the application did not start: {message}")],
    };
    laravel::testing::__seed_test(&application, name);
    crate::fake_values::seed(name);
    *running() = Some(Running {
        application: application.clone(),
        responses: Vec::new(),
        failures: Vec::new(),
        query_counts: Vec::new(),
    });

    // `scope` boots the application, which borrows and migrates the test database, and may panic.
    let reply = quietly(|| {
        runtime.block_on(application.scope(async || context::enter(move || bridge::testing::run_test(index)).await))
    });

    let Running { responses, mut failures, query_counts, .. } = running().take().expect("the running test is gone");
    match reply {
        Ok(Ok(Reply::Done)) => {}
        Ok(Ok(Reply::Abort(status))) => failures.push(format!("the body returned Err(Abort({status}))")),
        Ok(Ok(reply)) => failures.push(format!("the body returned Err: {}", reply.into_error())),
        Ok(Err(error)) => failures.push(format!("the test did not run: {error}")),
        Err(message) => failures.push(format!("the test panicked: {message}")),
    }
    for (expected, count) in query_counts {
        let ran = count.load(Relaxed);
        if ran != expected {
            failures.push(format!("expected {expected} database {}, but {ran} ran", if expected == 1 { "query" } else { "queries" }));
        }
    }
    for slot in responses.iter().filter(|slot| !slot.read && slot.response.status().is_server_error()) {
        failures.push(format!(
            "{} returned {} and no assertion read it\n{}",
            slot.request,
            slot.response.status(),
            excerpt(&slot.response.text())
        ));
    }

    // A response panics in `Drop` when its body failed and no assertion read the failure.
    let _entered = runtime.enter();
    for slot in responses {
        if let Err(message) = quietly(move || drop(slot)) {
            failures.push(message);
        }
    }
    close_connections(runtime, &application);
    drop(application);
    crate::fake_values::unseed();
    let kept = crate::failure::live();
    if kept > 0 {
        failures.push(format!("the host still keeps {kept} failure handles after the test"));
    }
    failures
}

/// The slot lock goes when the application drops, but pooled connections close later and keep
/// their uncommitted write. The next test on the same slot then gets "database is locked".
fn close_connections(runtime: &Runtime, application: &Application) {
    let _ = runtime.block_on(application.scope(async || {
        let manager = laravel::db::manager();
        for name in manager.connection_names() {
            if let Ok(connection) = manager.connection(&name) {
                connection.close().await;
            }
        }
        Ok::<_, laravel::Error>(())
    }));
}

fn excerpt(text: &str) -> String {
    match text.char_indices().nth(300) {
        Some((at, _)) => format!("{}…", &text[..at]),
        None => text.to_owned(),
    }
}

/// With TRACE=1, names the thread of each dispatch function.
pub fn trace(function: &str, detail: &str) {
    if std::env::var_os("TRACE").is_some() {
        eprintln!("[thread {:?}] {function} {detail}", std::thread::current().id());
    }
}

/// `Test.get!` on the Roc thread of the test body.
pub fn get(path: String) -> u64 {
    send(Call { path, method: "GET".to_owned(), ..Call::default() })
}

/// The response id of a request that did not run. Its failure is already recorded.
const NOT_SENT: u64 = u64::MAX;

#[derive(Default, serde::Deserialize)]
#[serde(default)]
pub struct Call {
    path: String,
    method: String,
    headers: Vec<Header>,
    cookies_from: Vec<u64>,
    body_kind: BodyKind,
    /// JSON text when `body_kind` is `form` or `json`.
    body: String,
    #[serde(skip)]
    pub bytes: Vec<u8>,
    /// Empty, or the one page of the `Referer` header.
    from: Vec<String>,
    follow_redirects: bool,
    /// Empty, or the id of the one user that the request acts as.
    acting_as: Vec<i64>,
}

#[derive(Default, serde::Deserialize)]
#[serde(rename_all = "lowercase")]
enum BodyKind {
    #[default]
    #[serde(rename = "")]
    None,
    Bytes,
    Raw,
    Form,
    Json,
}

enum Body {
    Raw(Vec<u8>),
    Form(serde_json::Value),
    Json(serde_json::Value),
}

#[derive(serde::Deserialize)]
struct Header {
    name: String,
    value: String,
}

/// A form body is flat: each field is a scalar, as `serde_urlencoded` requires.
fn form_fields(text: &str) -> Result<serde_json::Value, String> {
    let value: serde_json::Value = serde_json::from_str(text).map_err(|error| format!("the form is not a record: {error}"))?;
    let serde_json::Value::Object(fields) = &value else {
        return Err("the form is not a record".to_owned());
    };
    if let Some((name, _)) = fields.iter().find(|(_, field)| field.is_object() || field.is_array()) {
        return Err(format!("the form field `{name}` has a nested value; a form takes only text, numbers, and Bool"));
    }
    Ok(value)
}

fn json_value(text: &str) -> Result<serde_json::Value, String> {
    serde_json::from_str(text).map_err(|error| format!("the JSON body is not valid: {error}"))
}

/// Records the failure of a request that did not run.
fn fail(failure: String) -> u64 {
    record(failure);
    NOT_SENT
}

/// `Test.request(..).send!()`. The request runs on the Roc thread of the test body, so a dispatch
/// function that the request calls runs inline on that thread.
pub fn send(call: Call) -> u64 {
    trace("Test.send!", &call.path);
    let label = format!("{} {}", call.method, call.path);
    let Ok(method) = call.method.parse::<laravel::http::Method>() else {
        return fail(format!("{label}: the method is not valid"));
    };
    let body = match call.body_kind {
        BodyKind::None => None,
        BodyKind::Raw => Some(Body::Raw(call.body.into_bytes())),
        BodyKind::Bytes => Some(Body::Raw(call.bytes)),
        BodyKind::Form => match form_fields(&call.body) {
            Ok(value) => Some(Body::Form(value)),
            Err(problem) => return fail(format!("{label}: {problem}")),
        },
        BodyKind::Json => match json_value(&call.body) {
            Ok(value) => Some(Body::Json(value)),
            Err(problem) => return fail(format!("{label}: {problem}")),
        },
    };
    let acting_as = match call.acting_as.first().copied() {
        Some(id) => match context::block_on(crate::auth::find(id)) {
            Ok(Some(user)) => Some(user),
            Ok(None) => return fail(format!("{label}: acting_as found no user with the id {id}")),
            Err(error) => return fail(format!("{label}: acting_as could not load the user with the id {id}: {error}")),
        },
        None => None,
    };
    let response = {
        let guard = running();
        let current = guard.as_ref().expect("no test is running");
        // A builder panics on a header that is not valid, and awaiting panics after ten redirects.
        quietly(|| {
            let mut request = current.application.request(method, &call.path);
            for header in &call.headers {
                request = request.header(&header.name, &header.value);
            }
            request = match body {
                None => request,
                Some(Body::Raw(bytes)) => request.body(bytes),
                Some(Body::Form(value)) => request.form(value),
                Some(Body::Json(value)) => request.json(value),
            };
            for id in &call.cookies_from {
                if let Some(slot) = usize::try_from(*id).ok().and_then(|id| current.responses.get(id)) {
                    request = request.with_cookies_from(&slot.response);
                }
            }
            if let Some(page) = call.from.first() {
                request = request.from(page);
            }
            if call.follow_redirects {
                request = request.follow_redirects();
            }
            if let Some(user) = &acting_as {
                request = request.acting_as(user);
            }
            request
        })
    };
    let response = response.and_then(|request| quietly(|| context::block_on(async move { Ok::<_, laravel::Error>(request.await) })));
    let response = match response {
        Ok(Ok(response)) => response,
        Ok(Err(error)) => return fail(format!("{label} did not run: {error}")),
        Err(message) => return fail(format!("{label} did not run: {message}")),
    };
    let mut running = running();
    let running = running.as_mut().expect("no test is running");
    running.responses.push(Slot { request: label, response, read: false });
    (running.responses.len() - 1) as u64
}

/// A check of `TestResponse`. `Json` holds JSON text.
pub enum Assertion {
    Bytes(Vec<u8>),
    Ok,
    Json(String),
    InertiaPage,
    InertiaComponent(String),
    InertiaHasCount { path: String, count: u64 },
    InertiaEquals { path: String, value: String },
    InertiaFlash { path: String, value: String },
    Status(u16),
    See(String),
    DontSee(String),
    Header { name: String, value: String },
    RedirectTo(String),
    Invalid(Vec<String>),
    /// `value` is JSON text.
    SessionHasInput { key: String, value: String },
    SessionMissingInput(String),
    Authenticated,
    Guest,
}

fn platform_json(text: &str) -> serde_json::Value {
    serde_json::from_str(text).expect("the platform sends JSON")
}

/// A failure is recorded, and the test goes on.
pub fn assert(id: u64, assertion: Assertion) {
    let mut running = running();
    let running = running.as_mut().expect("no test is running");
    if id == NOT_SENT {
        return;
    }
    let Some(slot) = usize::try_from(id).ok().and_then(|id| running.responses.get_mut(id)) else {
        running.failures.push(format!("the assertion names the response {id}, which this test did not get"));
        return;
    };
    slot.read = true;
    let response = &slot.response;
    let checked = quietly(|| match assertion {
        Assertion::Bytes(expected) => assert_eq!(response.bytes().as_ref(), expected.as_slice()),
        Assertion::Ok => {
            response.assert_ok();
        }
        Assertion::Json(expected) => {
            let expected = platform_json(&expected);
            response.assert_json(expected);
        }
        Assertion::InertiaPage => {
            response.assert_inertia();
        }
        Assertion::InertiaComponent(name) => {
            response.assert_inertia().component(&name);
        }
        Assertion::InertiaHasCount { path, count } => {
            let count = usize::try_from(count).expect("a page check counts fewer than usize::MAX items");
            response.assert_inertia().has_count(&path, count);
        }
        Assertion::InertiaEquals { path, value } => {
            let value = platform_json(&value);
            response.assert_inertia().equals(&path, value);
        }
        Assertion::InertiaFlash { path, value } => {
            let value = platform_json(&value);
            response.assert_inertia().flash(&path, value);
        }
        Assertion::Status(status) => {
            response.assert_status(status);
        }
        Assertion::See(text) => {
            response.assert_see(&text);
        }
        Assertion::DontSee(text) => {
            response.assert_dont_see(&text);
        }
        Assertion::Header { name, value } => {
            response.assert_header(&name, &value);
        }
        Assertion::RedirectTo(target) => {
            response.assert_redirect_to(&target);
        }
        Assertion::Invalid(fields) => {
            response.assert_invalid(&fields.iter().map(String::as_str).collect::<Vec<_>>());
        }
        Assertion::SessionHasInput { key, value } => {
            let value = platform_json(&value);
            response.assert_session_has_input(&key, value);
        }
        Assertion::SessionMissingInput(key) => {
            response.assert_session_missing_input(&key);
        }
        Assertion::Authenticated => {
            response.assert_authenticated();
        }
        Assertion::Guest => {
            response.assert_guest();
        }
    });
    if let Err(message) = checked {
        running.failures.push(message);
    }
}

/// A check of a table in the test database. `Has` and `Missing` hold the columns as JSON text.
pub enum DatabaseAssertion {
    Has(String),
    Missing(String),
    Count(u64),
}

/// `Test.assert_database_has!` and its siblings. A failure is recorded, and the test goes on.
pub fn assert_database(table: String, assertion: DatabaseAssertion) {
    let application = running().as_ref().expect("no test is running").application.clone();
    let columns = platform_json;
    let checked = quietly(|| {
        let assertion = match &assertion {
            DatabaseAssertion::Has(text) => application.assert_database_has(&table, columns(text)),
            DatabaseAssertion::Missing(text) => application.assert_database_missing(&table, columns(text)),
            DatabaseAssertion::Count(count) => application.assert_database_count(&table, *count),
        };
        tokio::runtime::Handle::current().block_on(assertion.into_future())
    });
    if let Err(message) = checked {
        record(without_location(message));
    }
}

/// `Test.expects_database_query_count!`. Each call counts on its own, as in Laravel.
pub fn expect_query_count(expected: u64) {
    match context::block_on(async { Ok(count_queries()) }) {
        Ok(count) => running().as_mut().expect("no test is running").query_counts.push((expected, count)),
        Err(error) => record(format!("Test.expects_database_query_count!: {error}")),
    }
}

/// The number of queries from this call to the end of the application. Must run in a Laravel context.
pub fn count_queries() -> Arc<AtomicU64> {
    let count = Arc::new(AtomicU64::new(0));
    let counted = Arc::clone(&count);
    laravel::db::manager().listen(move |_| {
        counted.fetch_add(1, Relaxed);
    });
    count
}

/// `Test.travel!`. The clock stays at the new time until the application of the test drops.
pub fn travel(seconds: u64) {
    let application = running().as_ref().expect("no test is running").application.clone();
    if let Err(message) = quietly(|| {
        application.travel(Duration::from_secs(seconds));
    }) {
        record(format!("Test.travel! by {seconds} seconds: {message}"));
    }
}

fn record(failure: String) {
    running().as_mut().expect("no test is running").failures.push(failure);
}

/// The framework names the host line that made the assertion, which means nothing to a Roc test.
fn without_location(message: String) -> String {
    match message.split_once("\n\nat ") {
        Some((text, _)) => text.to_owned(),
        None => message,
    }
}
