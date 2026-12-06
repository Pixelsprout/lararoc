//! The host command `test`. Each feature test of the Application runs in a new Laravel
//! application on a migrated test database, and each failed assertion is recorded, not thrown.

use std::any::Any;
use std::cell::Cell;
use std::panic::{self, AssertUnwindSafe};
use std::path::Path;
use std::process::ExitCode;
use std::sync::{Mutex, MutexGuard, PoisonError};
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
}

static RUNNING: Mutex<Option<Running>> = Mutex::new(None);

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
    *running() = Some(Running { application: application.clone(), responses: Vec::new(), failures: Vec::new() });

    // `scope` boots the application, which borrows and migrates the test database, and may panic.
    let reply = quietly(|| {
        runtime.block_on(application.scope(async || context::enter(move || bridge::testing::run_test(index)).await))
    });

    let Running { responses, mut failures, .. } = running().take().expect("the running test is gone");
    match reply {
        Ok(Ok(Reply::Done)) => {}
        Ok(Ok(Reply::Abort(status))) => failures.push(format!("the body returned Err(Abort({status}))")),
        Ok(Ok(reply)) => failures.push(format!("the body returned Err: {}", reply.into_error())),
        Ok(Err(error)) => failures.push(format!("the test did not run: {error}")),
        Err(message) => failures.push(format!("the test panicked: {message}")),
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
    send(Call { path, method: "GET".to_owned(), headers: Vec::new(), cookies_from: Vec::new(), body: String::new(), acting_as: Vec::new() })
}

#[derive(serde::Deserialize)]
pub struct Call {
    path: String,
    method: String,
    headers: Vec<Header>,
    cookies_from: Vec<u64>,
    /// Empty sends no body.
    #[serde(default)]
    body: String,
    /// Empty, or the id of the one user that the request acts as.
    #[serde(default)]
    acting_as: Vec<i64>,
}

#[derive(serde::Deserialize)]
struct Header {
    name: String,
    value: String,
}

/// `Test.request(..).send!()`. The request runs on the Roc thread of the test body, so a dispatch
/// function that the request calls runs inline on that thread.
pub fn send(call: Call) -> u64 {
    trace("Test.send!", &call.path);
    let label = format!("{} {}", call.method, call.path);
    let Ok(method) = call.method.parse::<laravel::http::Method>() else {
        running().as_mut().expect("no test is running").failures.push(format!("{label}: the method is not valid"));
        return u64::MAX;
    };
    let request = {
        let guard = running();
        let current = guard.as_ref().expect("no test is running");
        let mut request = current.application.request(method, &call.path);
        for header in &call.headers {
            request = request.header(&header.name, &header.value);
        }
        if !call.body.is_empty() {
            request = request.body(call.body.clone());
        }
        for id in &call.cookies_from {
            if let Some(slot) = usize::try_from(*id).ok().and_then(|id| current.responses.get(id)) {
                request = request.with_cookies_from(&slot.response);
            }
        }
        request
    };
    let acting_as = call.acting_as.first().copied();
    let response = context::block_on(async move {
        let request = match acting_as {
            Some(id) => match crate::auth::find(id).await? {
                Some(user) => request.acting_as(&user),
                None => return Err(laravel::Error::msg(format!("acting_as found no user with the id {id}"))),
            },
            None => request,
        };
        Ok::<_, laravel::Error>(request.await)
    });
    let mut running = running();
    let running = running.as_mut().expect("no test is running");
    match response {
        Ok(response) => {
            running.responses.push(Slot { request: label, response, read: false });
            (running.responses.len() - 1) as u64
        }
        Err(error) => {
            running.failures.push(format!("{label} did not run: {error}"));
            u64::MAX
        }
    }
}

/// A check of `TestResponse`. `Json` holds JSON text.
pub enum Assertion {
    Ok,
    Json(String),
    InertiaPage,
    InertiaComponent(String),
    Status(u16),
    See(String),
    DontSee(String),
    Header { name: String, value: String },
    RedirectTo(String),
}

/// A failure is recorded, and the test goes on.
pub fn assert(id: u64, assertion: Assertion) {
    let mut running = running();
    let running = running.as_mut().expect("no test is running");
    let Some(slot) = usize::try_from(id).ok().and_then(|id| running.responses.get_mut(id)) else {
        running.failures.push(format!("the assertion names the response {id}, which this test did not get"));
        return;
    };
    slot.read = true;
    let response = &slot.response;
    let checked = quietly(|| match assertion {
        Assertion::Ok => {
            response.assert_ok();
        }
        Assertion::Json(expected) => {
            let expected: serde_json::Value = serde_json::from_str(&expected).expect("the platform sends JSON");
            response.assert_json(expected);
        }
        Assertion::InertiaPage => {
            response.assert_inertia();
        }
        Assertion::InertiaComponent(name) => {
            response.assert_inertia().component(&name);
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
    let columns = |text: &str| serde_json::from_str::<serde_json::Value>(text).expect("the platform sends JSON");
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
