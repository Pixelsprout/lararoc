//! The Roc routes. Each route takes one slot of a pool of const generic handlers, so each has its
//! own framework identity, and `laravel::url::route` builds its URL.

use std::sync::OnceLock;

use laravel::Application;
use laravel::console::{Commands, Console, clap};
use laravel::auth::{AuthConfig, Authenticate, RedirectIfAuthenticated, __PageKind};
use laravel::foundation::ApplicationBuilder;
use laravel::http::{IntoResponse, Json, Redirect, Request, Response};
use laravel::inertia;
use laravel::cookie::EncryptCookies;
use laravel::http::middleware::PreventRequestForgery;
use laravel::session::{Session, StartSession};
use laravel::routing::{Route, Router};
use serde::Deserialize;

use crate::bridge::describe::RouteDescription;
use crate::bridge::{self, Reply, Snapshot, Target};
use crate::roc_platform_abi::Group;
use crate::context::{self, Context};

// Keep equal to `Route.limit` in `platform/Route.roc`.
pub const POOL_SIZE: usize = 1024;

struct Slot {
    group: Group,
    index: u64,
    method: String,
    uri: String,
    name: Option<String>,
    without: Vec<String>,
    middleware: Vec<String>,
}

// The command `test` configures one application per test from the same description, so the
// first one fills the table.
static TABLE: OnceLock<Vec<Slot>> = OnceLock::new();

/// Fills the slot table, web routes first, and replaces `route:list`.
pub fn install(builder: ApplicationBuilder, web: Vec<RouteDescription>, api: Vec<RouteDescription>) -> ApplicationBuilder {
    TABLE.get_or_init(|| {
        let slots = |group: Group, routes: Vec<RouteDescription>| {
            routes.into_iter().enumerate().map(move |(index, route)| Slot {
                group,
                index: index as u64,
                method: route.method,
                uri: route.uri,
                name: Some(route.name).filter(|name| !name.is_empty()),
                without: route.without,
                middleware: route.middleware,
            })
        };
        let table: Vec<Slot> = slots(Group::Web, web).chain(slots(Group::Api, api)).collect();
        assert!(table.len() <= POOL_SIZE, "{} routes, and the pool has {POOL_SIZE} slots", table.len());
        table
    });
    builder.with_commands(|commands: &mut Commands, _| {
        commands.add::<RouteList>();
    })
}

pub fn register(group: Group, router: &mut Router) {
    let table = TABLE.get().expect("routing::install runs before the routes register");
    for (slot, route) in table.iter().enumerate().filter(|(_, route)| route.group == group) {
        let registered = (pool()[slot].add)(router, &route.method, &route.uri);
        for built_in in &route.without {
            match built_in.as_str() {
                "EncryptCookies" => registered.without_middleware::<EncryptCookies>(),
                "PreventRequestForgery" => registered.without_middleware::<PreventRequestForgery>(),
                "StartSession" => registered.without_middleware::<StartSession>(),
                other => panic!("the platform sent an unknown built-in middleware {other}"),
            };
        }
        for built_in in &route.middleware {
            match built_in.as_str() {
                "Authenticate" => registered.middleware(Authenticate),
                "AuthenticateToken" => registered.middleware(Authenticate::via::<crate::auth::RocTokens>()),
                "RedirectIfAuthenticated" => registered.middleware(RedirectIfAuthenticated),
                other => panic!("the platform sent an unknown route middleware {other}"),
            };
        }
    }
}

/// Marks the route named `login` as the login page, and the route named `dashboard`, else
/// `home`, as the home page, as Laravel finds these pages by name. `Route.problems` keeps these
/// routes to `GET` or `ANY`.
pub fn mark_pages(auth: &mut AuthConfig) {
    let table = TABLE.get().expect("routing::install runs before the pages are marked");
    let slot_named = |name: &str| table.iter().position(|route| route.name.as_deref() == Some(name));
    if let Some(slot) = slot_named("login") {
        (pool()[slot].page)(auth, __PageKind::Login);
    }
    if let Some(slot) = slot_named("dashboard").or_else(|| slot_named("home")) {
        (pool()[slot].page)(auth, __PageKind::Home);
    }
}

pub fn snapshot(request: &Request) -> Snapshot {
    let headers = request
        .headers()
        .iter()
        .filter_map(|(name, value)| Some((name.as_str().to_owned(), value.to_str().ok()?.to_owned())))
        .collect();
    let params = request.current_route().map(|route| route.params().to_vec()).unwrap_or_default();
    let mut input = body_input(request);
    input.extend(query_input(request));
    Snapshot { method: request.method().to_string(), path: request.path().to_string(), headers, params, input }
}

/// The fields of a form body or a JSON object body, which Laravel `input` reads before the query.
/// `parse` returns them after `TrimStrings` and `ConvertEmptyStringsToNull`. A value that is not
/// a string, a number, or a bool is left out, so a field that became `null` reads as missing.
fn body_input(request: &Request) -> Vec<(String, String)> {
    let Ok(fields) = request.parse::<serde_json::Map<String, serde_json::Value>>() else {
        return Vec::new();
    };
    fields
        .into_iter()
        .filter_map(|(name, value)| {
            let text = match value {
                serde_json::Value::String(text) => text,
                serde_json::Value::Number(number) => number.to_string(),
                serde_json::Value::Bool(flag) => flag.to_string(),
                _ => return None,
            };
            Some((name, text))
        })
        .collect()
}

/// The input that `Request.validate!` reads, as Laravel `all()`: the query, then the body over it.
/// It keeps the JSON values, and a field that became `null` stays `null`.
pub fn validation_input(request: &Request) -> serde_json::Map<String, serde_json::Value> {
    let mut input: serde_json::Map<String, serde_json::Value> =
        query_input(request).into_iter().map(|(name, value)| (name, serde_json::Value::String(value))).collect();
    if let Ok(body) = request.parse::<serde_json::Map<String, serde_json::Value>>() {
        input.extend(body);
    }
    input
}

/// Laravel keeps query transforms private. Keep this in step with its default middleware.
fn query_input(request: &Request) -> Vec<(String, String)> {
    const UNTRIMMED: [&str; 3] = ["password", "password_confirmation", "current_password"];
    form_urlencoded::parse(request.uri().query().unwrap_or_default().as_bytes())
        .into_owned()
        .filter_map(|(name, value)| {
            let value = if UNTRIMMED.contains(&name.as_str()) {
                value
            } else {
                value.trim_matches(|c: char| c.is_whitespace() || c == '\0').to_owned()
            };
            (!value.is_empty()).then_some((name, value))
        })
        .collect()
}

/// What a Roc handler or middleware reads of the request: its snapshot, its session for
/// `respond`, and a context with the session and the validation input.
pub fn capture(request: &Request) -> (Snapshot, Option<Session>, Context) {
    let context = Context::capture().with_session(request).with_input(validation_input(request));
    (snapshot(request), request.session().ok().cloned(), context)
}

async fn roc_route<const SLOT: usize>(mut request: Request) -> laravel::Result<Response> {
    let route = &TABLE.get().expect("a route ran before the table was filled")[SLOT];
    let (group, index) = (route.group, route.index);
    // A body over the limit fails with 413, and a body that does not parse fails with 400.
    request.load_input().await?;
    let (snapshot, session, context) = capture(&request);
    let (parts, body) = request.into_http().into_parts();
    let context = context.with_body(context::replay(body).await?);
    let (reply, _) = context::enter_with(context.with_parts(parts), move || {
        crate::testing::trace("handler", &snapshot.path);
        bridge::routing::handle(group, index, snapshot)
    })
    .await?;
    respond(reply, session.as_ref())
}

/// The URL of a named route. `params` is the JSON object of `Url.route!` or `Redirect.route`.
pub fn url(name: &str, params: &str) -> laravel::Result<String> {
    let table = TABLE.get().expect("a URL was built before the table was filled");
    let Some(slot) = table.iter().position(|route| route.name.as_deref() == Some(name)) else {
        return Err(laravel::Error::msg(format!("Route [{name}] not defined.")));
    };
    let params: serde_json::Map<String, serde_json::Value> =
        serde_json::from_str(params).map_err(|error| laravel::Error::msg(format!("the route parameters are not a JSON object: {error}")))?;
    let pairs: Vec<(String, String)> = params
        .into_iter()
        .filter_map(|(key, value)| {
            let text = match value {
                serde_json::Value::Null => return None,
                serde_json::Value::String(text) => text,
                other => other.to_string(),
            };
            Some((key, text))
        })
        .collect();
    route_url(slot, pairs)
}

/// `laravel-rust` keeps this key `pub(crate)`, so a later version can change it. A host test checks it.
const INTENDED: &str = "url.intended";

/// The page that `Authenticate` kept when it sent a guest to log in. The session forgets it.
fn pull_intended(session: &Session) -> Option<String> {
    session.pull::<String>(INTENDED)
}

/// `Redirect.intended`: the kept page, else the URL of the named route.
fn intended_url(session: Option<&Session>, name: &str, params: &str) -> laravel::Result<String> {
    match session.and_then(pull_intended) {
        Some(page) => Ok(page),
        None => url(name, params),
    }
}

#[derive(Deserialize)]
pub struct Header {
    pub name: String,
    pub value: String,
}

#[derive(Deserialize)]
struct PageFlashEntry {
    key: String,
    value: String,
}

fn asset(path: &str) -> laravel::Result<Response> {
    use std::path::Path;
    let missing = || laravel::abort(404);
    let relative = path.strip_prefix('/').ok_or_else(missing)?;
    let mut file = Path::new("public").to_path_buf();
    if file.is_symlink() {
        return Err(missing());
    }
    for part in relative.split('/') {
        if part.is_empty() || part.starts_with('.') || !part.bytes().all(|b| b.is_ascii_alphanumeric() || b"-_.".contains(&b)) {
            return Err(missing());
        }
        file.push(part);
        if file.is_symlink() {
            return Err(missing());
        }
    }
    let mime = match file.extension().and_then(|ext| ext.to_str()) {
        Some("wasm") => "application/wasm",
        Some("mjs" | "js") => "text/javascript",
        Some("css") => "text/css",
        Some("woff2") => "font/woff2",
        _ => return Err(missing()),
    };
    Ok(laravel::http::File::new(file).content_type(mime).with_header("Cache-Control", "no-store").into_response())
}

/// `session` is None on a route without `StartSession`.
pub fn respond(reply: Reply, session: Option<&Session>) -> laravel::Result<Response> {
    if let Some(page_flash) = reply.page_flash() {
        queue_page_flash(page_flash)?;
    }
    let (response, headers) = match reply {
        Reply::Json { status, body, headers, .. } => {
            let body: serde_json::Value = serde_json::from_str(&body).map_err(|_| laravel::abort(500))?;
            (Json(body).with_status(status), headers)
        }
        Reply::Inertia { status, component, props, headers, .. } => {
            let props: serde_json::Value = serde_json::from_str(&props).map_err(|_| laravel::abort(500))?;
            (inertia::render(component, props).into_response().with_status(status), headers)
        }
        Reply::Asset { status, path, headers, .. } => (asset(&path)?.with_status(status), headers),
        Reply::Bytes { status, body, headers, .. } => (body.into_response().with_status(status), headers),
        Reply::Text { status, text, headers, .. } => (text.into_response().with_status(status), headers),
        Reply::Redirect { status, target, headers, .. } => {
            let target = match target {
                Target::Path(path) => path,
                Target::Route { name, params } => url(&name, &params)?,
                Target::Intended { name, params } => intended_url(session, &name, &params)?,
            };
            (Redirect::to(target).status(status).into_response(), headers)
        }
        other => return Err(other.into_error()),
    };
    with_headers(response, &headers)
}

/// Queues the page flash of a `Reply`, in list order. `inertia::flash` fails on a route without the
/// Inertia middleware.
fn queue_page_flash(page_flash: &str) -> laravel::Result<()> {
    if page_flash.is_empty() {
        return Ok(());
    }
    let entries: Vec<PageFlashEntry> = serde_json::from_str(page_flash).map_err(|_| laravel::abort(500))?;
    for entry in entries {
        let value: serde_json::Value = serde_json::from_str(&entry.value).map_err(|_| laravel::abort(500))?;
        inertia::flash(entry.key, value)?;
    }
    Ok(())
}

/// Adds the headers of a `Reply`, which are JSON text or empty.
pub fn with_headers(response: Response, headers: &str) -> laravel::Result<Response> {
    if headers.is_empty() {
        return Ok(response);
    }
    let headers: Vec<Header> = serde_json::from_str(headers).map_err(|_| laravel::abort(500))?;
    Ok(headers.into_iter().fold(response, |response, header| response.with_header(header.name, header.value)))
}

fn route_name(handler: &str) -> Option<Option<&'static str>> {
    let slot: usize = handler
        .strip_prefix(concat!(module_path!(), "::roc_route<"))?
        .strip_suffix('>')?
        .parse()
        .ok()?;
    let route = TABLE.get()?.get(slot)?;
    Some(route.name.as_deref())
}

/// List registered routes.
#[derive(clap::Parser)]
#[command(name = "route:list")]
struct RouteList {
    /// Print the routes as JSON.
    #[arg(long)]
    json: bool,
    /// Only include URIs containing this text.
    #[arg(long, value_name = "TEXT")]
    path: Option<String>,
    /// Only include routes that answer this method.
    #[arg(long, value_name = "METHOD")]
    method: Option<String>,
}

#[laravel::console::command]
impl RouteList {
    async fn handle(self, app: &Application, console: &mut Console) -> laravel::Result<()> {
        let routes: Vec<_> = app
            .routes()
            .iter()
            .filter(|route| self.path.as_ref().is_none_or(|path| route.uri.contains(path.as_str())))
            .filter(|route| {
                self.method.as_ref().is_none_or(|method| {
                    route.methods.iter().any(|candidate| candidate.eq_ignore_ascii_case("ANY") || candidate.eq_ignore_ascii_case(method))
                })
            })
            .collect();

        if self.json {
            let mut listed = Vec::with_capacity(routes.len());
            for route in &routes {
                let mut value = serde_json::to_value(route)?;
                value["name"] = route_name(&route.handler).flatten().into();
                listed.push(value);
            }
            console.line(serde_json::to_string(&listed)?);
            return Ok(());
        }

        if routes.is_empty() {
            console.info("No routes found.");
            return Ok(());
        }

        let rows = routes.iter().map(|route| {
            let name = match route_name(&route.handler) {
                Some(name) => name.unwrap_or("Closure").to_owned(),
                None => route.handler.clone(),
            };
            [route.methods.join("|"), route.uri.clone(), name]
        });
        console.table(["Method", "URI", "Name"], rows);
        Ok(())
    }
}

struct Entry {
    add: for<'a> fn(&'a mut Router, &str, &str) -> &'a mut Route,
    url: fn(Vec<(String, String)>) -> laravel::Result<String>,
    page: fn(&mut AuthConfig, __PageKind),
}

fn add_slot<'a, const SLOT: usize>(router: &'a mut Router, method: &str, uri: &str) -> &'a mut Route {
    match method {
        "GET" => router.get(uri, roc_route::<SLOT>),
        "POST" => router.post(uri, roc_route::<SLOT>),
        "PUT" => router.put(uri, roc_route::<SLOT>),
        "PATCH" => router.patch(uri, roc_route::<SLOT>),
        "DELETE" => router.delete(uri, roc_route::<SLOT>),
        "ANY" => router.any(uri, roc_route::<SLOT>),
        "FALLBACK" => router.fallback(roc_route::<SLOT>),
        other => panic!("the platform sent an unknown route method {other}"),
    }
}

fn url_slot<const SLOT: usize>(params: Vec<(String, String)>) -> laravel::Result<String> {
    laravel::url::route(roc_route::<SLOT>, params)
}

fn page_slot<const SLOT: usize>(auth: &mut AuthConfig, kind: __PageKind) {
    auth.__page(kind, roc_route::<SLOT>, "the route name");
}

fn route_url(slot: usize, params: Vec<(String, String)>) -> laravel::Result<String> {
    (pool()[slot].url)(params)
}

fn pool() -> &'static [Entry] {
    static POOL: OnceLock<Vec<Entry>> = OnceLock::new();
    POOL.get_or_init(entries)
}

macro_rules! block {
    ($entries:ident, $high:literal, $($low:literal)*) => {
        $( $entries.push(Entry { add: add_slot::<{ $high * 32 + $low }>, url: url_slot::<{ $high * 32 + $low }>, page: page_slot::<{ $high * 32 + $low }> }); )*
    };
}

macro_rules! entries {
    ($($high:literal)*) => {
        fn entries() -> Vec<Entry> {
            let mut entries = Vec::with_capacity(POOL_SIZE);
            $( block!(entries, $high, 0 1 2 3 4 5 6 7 8 9 10 11 12 13 14 15 16 17 18 19 20 21 22 23 24 25 26 27 28 29 30 31); )*
            entries
        }
    };
}

entries!(0 1 2 3 4 5 6 7 8 9 10 11 12 13 14 15 16 17 18 19 20 21 22 23 24 25 26 27 28 29 30 31);

#[cfg(test)]
mod tests {
    use laravel::auth::{Authenticate, __PageKind};
    use laravel::http::Request;
    use laravel::testing::MakesHttpRequests;

    async fn secret() -> &'static str {
        "secret"
    }

    async fn login() -> &'static str {
        "login"
    }

    async fn peek(request: Request) -> laravel::Result<String> {
        Ok(super::pull_intended(request.session()?).unwrap_or_default())
    }

    // `laravel-rust` keeps the key `pub(crate)`, so only a round trip through `Authenticate` checks it.
    #[test]
    fn the_host_reads_the_page_that_authenticate_keeps() {
        let dir = crate::test_support::TempDir::new("intended");
        let application = laravel::Application::configure()
            .for_testing(dir.path())
            .with_auth(|auth, _| {
                auth.session::<crate::auth::RocUsers>();
                auth.__page(__PageKind::Login, login, "the host test");
            })
            .with_routing(|routing, _| {
                routing.web(|route| {
                    route.get("/secret", secret).middleware(Authenticate);
                    route.get("/login", login);
                    route.get("/peek", peek);
                });
            })
            .create();
        let peeked = crate::test_support::runtime().block_on(application.scope(async || {
            let rejected = application.get("/secret").await;
            rejected.assert_redirect_to("/login");
            Ok::<_, laravel::Error>(application.get("/peek").with_cookies_from(&rejected).await.text())
        }));
        assert_eq!(peeked.unwrap(), "http://localhost/secret");
    }
}
