# Laravel Rust runtime surface

Research ticket: "Laravel Rust runtime surface".

## Question

A Roc platform host wraps `laravel-rust`. The host is compiled once. The Roc app supplies routes, handlers, models, migrations, and commands at run time. For each framework feature that `example-app` uses, does `laravel-rust` expose a runtime API below the macro or generic type, or is the feature compile-time only?

## Sources

- Framework clone: `/private/tmp/claude-501/s/733879081706/scratchpad/refs/lrs`, commit `213c0c6`, workspace version `0.1.6`. All paths below are relative to this clone unless they start with `example-app/`.
- Model app: `example-app/` (`Cargo.lock` pins `laravel-rust 0.1.5`).
- Published source: `~/.cargo/registry/src/*/laravel-rust-*-0.1.5`. I spot-checked the two hardest blockers there (`Migrations::__new`, `Step`, `Commands::add`). They match 0.1.6. I did not diff the other items.
- Line numbers are from the 0.1.6 clone.

"Verified" means I read the source. "Inference" means a design conclusion that I did not compile or run. No host code was compiled for this ticket.

## Summary

Most of the framework is a set of runtime builders. The macros (`#[command]`, `#[listener]`, `#[config::section]`, `#[schedule::tasks]`, `#[seeder]`, `#[singleton]`) submit `inventory` records. `ApplicationBuilder::try_create` reads the records of the crate named `app` (`src/foundation/mod.rs:1017`, `:1041`). Each macro has a builder method that does the same registration with a closure, except for the cases in "Blockers".

The framework identifies things by Rust type (`TypeId`), not by name: route handlers, middleware, events, container services, config sections. A host that uses one closure type or one struct for all Roc items gets one identity for all of them. This is the recurring limit.

### Table

| Feature | Runtime API | Blocker or none |
| --- | --- | --- |
| Route with dynamic handler | `Router::on(&[Method], &str, handler)`; handler is any `Clone + Send + Sync + 'static` closure, for example `move \|req: Request\| async move { .. }` | None for dispatch. Partial: all Roc routes share one `HandlerId`, so `url::route(handler)`, `route:list` names, and auth pages cannot tell them apart |
| Route groups, prefix, domain | `Router::prefix/domain/middleware(..).group(\|r\| ..)`, `Router::group` | None |
| Fallback | `Router::fallback(handler)` | None |
| `without_middleware` | `Route::without_middleware::<M>()`, `RouteGroup::without_middleware::<M>()` | Partial: generic over a type. Host must hard-code one call per known middleware type. All Roc middleware is one type |
| Custom middleware | `impl http::Middleware for HostType`; `MiddlewareGroup::append`, `Route::middleware` | None. One host type covers all Roc middleware |
| Built-in middleware | `MiddlewareConfig::default()` installs them; `replace`, `remove::<M>()`, `web(..)`, `api(..)` | None |
| `HandleInertiaRequests` | `impl inertia::Middleware for HostType`; `inertia::middleware(host_value)` | None |
| `Application::configure()` builder | `with_routing`, `with_middleware`, `with_auth`, `with_events`, `with_commands`, `with_schedule`, `with_config`, `with_services`: each takes `FnOnce + 'static` | None |
| `with_migrations` | `Migrations::__new(build, unit_tests, Vec<__Migration>)` (hidden) | **Blocker**: `Step` holds a plain `fn` pointer and a `&'static str` name. No closure, no runtime constructor |
| `with_schema` | Not needed. `SchemaDumps::for_connection` reads `database/schema/*` from disk | None |
| Schema builder | `tx.schema().create(String, \|table\| ..)`, `Blueprint` methods take `&str` | None |
| Inertia `render`, dynamic props | `inertia::render(String, serde_json::Value)`; `Props::new().insert(key, value)` | None |
| Inertia shared props | `inertia::Middleware::share(&self, &Request) -> Result<Props>`; `inertia::share(key, value)` | None |
| Config and `.env` | `Env::from_process()` reads `.env` at start; `with_config(\|config, env\| ..)`; `env.get::<T>(key)`; `config.set(T)`; `with_env(s)` | None. Sections are keyed by Rust type: host needs one section type holding a map |
| Models without `#[model]` | None | **Blocker**: `Model` needs `const META` and associated types per Rust type |
| Queries without models | `db::table(String)`, `col(String)`, `Values::new().set(..)`, `Builder::into_query()`, `AnyConnection::query(sql).bind(Value)`, `AnyRow::column_names/try_get` | None for typed access. Partial: no public "decode any column to a dynamic value" (`AnyRow::value` is `pub(crate)`) |
| Console commands without `#[command]` | `Commands::add::<C: Command>()` only | **Blocker**: one Rust type per command; name comes from `clap::Parser`; runner is a `fn` pointer |
| Schedule | `with_schedule`, `Schedule::command(String)`, `Schedule::call(closure)` | None |
| Events and listeners | `Dispatcher::listen::<E, _, _>(closure)`; `event::dispatch(E)` | None. Events are keyed by `TypeId`: host needs one event type and its own name routing |
| Broadcast channels | `Channels::private(&str, closure)`, `presence(..)`; `routing.channels(..)` | None |
| Broadcasting an event | `broadcast::private(name).send(event_name, payload)` (anonymous) | None for anonymous. Typed `Broadcast` events use `inventory` |
| Auth session setup | `AuthConfig::session::<P: UserProvider>()` with a host-written provider | Partial: `model::Users<M>` needs a `Model`. Host must write its own `UserProvider` and user type. Auth pages are keyed by handler type |
| Container | `Registrar::instance/bind/singleton(_as)`, `laravel::resolve::<T>()`, `Application::resolve::<T>()` | None for host types. Keyed by `TypeId`: Roc cannot define new service types |
| `Inject<T>` | Extractor for Rust handler signatures; equal to `laravel::resolve::<T>().await` | Not usable from Roc directly. Host must expose each service as an effect |
| Seeders | None (`Seeders` only has `discover`) | **Blocker**: `inventory` records with `fn` pointers |
| `Application::run()` | Owns process: argv, `.env` export, logging, tokio runtime, command dispatch | None. Constraint: call from a synchronous `main`, outside any tokio runtime |

## Findings by feature

### 1. Application builder and discovery

Verified.

- `Application::configure()` returns `ApplicationBuilder` (`src/foundation/mod.rs`). Each `with_*` method stores a boxed `FnOnce(&mut Registrar, &Config)` (`registration`, same file). Signatures: `with_config` `:492`, `with_services` `:524`, `with_events` `:539`, `with_auth` `:567`, `with_routing` `:607`, `with_middleware` `:637`, `with_commands` `:691`, `with_seeders` `:706`, `with_schedule` `:721`, `with_migrations` `:749`, `with_schema` `:768`.
- The closures are `FnOnce + 'static`, not `Send`. A host can move Roc-derived data into them.
- `try_create` (`:984`) runs: read env, build `Config`, run provider `config` hooks, `config.discover("app", ..)` (`:1017`), run `with_config` closures, run provider `register` hooks, `registrar.discover("app")` (`:1041`), run the `with_*` closures, validate, compile the route table into an `axum::Router`.
- Discovery is `inventory`-based. `Registrar::discover(crate_name)` filters records by crate name (`src/container/registrar.rs:675`). The name `"app"` is hard-coded. A crate with another library name must call `app.discover(env!("CARGO_CRATE_NAME"))` from a `ServiceProvider`.
- `Registrar` exposes the same builders that the `with_*` methods use: `events()`, `routing()`, `middleware()`, `commands()`, `schedule()`, `migrations()`, `cache()`, `queue()`, and so on (`src/container/registrar.rs:153-437`).

Inference: the host builds the whole app from one Roc-returned description inside these closures. The host never needs `inventory` for Roc items.

### 2. Routes

Verified.

- `Router::get/post/put/patch/delete/options/any/on` take `uri: &str` and `handler: H where H: Handler<T>` (`crates/http/src/routing/router.rs:170`).
- `Handler<T>` is implemented for `F: FnOnce(args..) -> Fut + Clone + Send + Sync + 'static` where each argument is an axum extractor (`crates/http/src/routing/handler.rs:74-`). Closures qualify. The framework itself registers a capturing closure that takes `Request` in `Router::redirect_with` (`router.rs`).
- Routes are stored as `axum::routing::MethodRouter` values in a `Vec<Route>`. Nothing is a `fn` pointer.
- Groups: `Router::prefix(&str)`, `domain(&str)`, `middleware(impl IntoMiddleware)`, `with_head`, `group(FnOnce(&mut Router))` (`router.rs:309-373`, `RouteGroup` `:419-521`).
- Fallback: `Router::fallback(handler)` (`router.rs:298`).
- `without_middleware::<M: 'static>()` exists on `Router`, `RouteGroup`, and `Route` (`:349`, `:498`, `:620`). It records `TypeId::of::<M>()`.
- `Routing::web/api/routes(impl FnOnce(&mut Router) + 'static)`, `health(&str)`, `api_prefix(&str)` (`crates/http/src/routing/files.rs`). `channels(..)` is in `crates/http/src/broadcast/channels.rs:472`.
- `Request` gives runtime access to path, headers, cookies, route params (`request.route(name)`, `current_route().params()`), session, and input (`crates/http/src/http/request.rs`, `crates/http/src/routing/request.rs`).
- Responses: `Json<serde_json::Value>`, `String`, `Redirect`, `Response::new(..).with_status(..)`, `laravel::abort(status)` all implement `IntoResponse` (`crates/http/src/http/into_response.rs`).

Limit (verified): the framework names a route by its handler type. `Target::Handler(HandlerId::of_type::<H>())` (`router.rs:211`). `HandlerId` is `TypeId` plus `type_name` (`handler.rs:42`). `RouteTable::only_route` fails when one handler type serves several URIs (`crates/http/src/routing/table.rs:319`). There are no string route names.

Consequences when all Roc routes share one closure type:

- `laravel::url::route(handler, params)` and the template `route("..")` helper cannot address a Roc route.
- `route:list` prints the same closure type name for every Roc route.
- `request.route_is(handler)` is useless.

Inference: the host keeps its own name-to-URI table and builds URLs itself. Dispatch is not affected.

### 3. Middleware

Verified.

- `trait Middleware: Send + Sync + 'static { fn handle(&self, request: Request, next: Next) -> impl Future<Output = Result<Response>> + Send; }` (`crates/http/src/http/middleware/pipeline.rs:53`). `#[middleware]` only generates a unit struct and this impl (`macros/http/src/middleware.rs`).
- Any `M: Middleware` is `IntoMiddleware` (`pipeline.rs:822`). Tower layers work through `http::layer(..)`.
- `MiddlewareGroup::append/prepend/replace/remove::<M>()/contains::<M>()` (`pipeline.rs:639-`). `MiddlewareConfig::append/prepend/replace/remove/web/api/trust_proxies/trust_hosts` (`pipeline.rs:1084-1121`).
- Defaults (`crates/http/src/defaults.rs:12`): global = `SecurityHeaders`, `TrustHosts`, `HandleCors`, `SpoofMethods`, `TrimStrings`, `ConvertEmptyStringsToNull`; web = `EncryptCookies`, `StartSession`, `PreventRequestForgery`; api = empty. The host gets them without any call.
- Middleware identity is `TypeId` (`pipeline.rs:824`). `remove::<M>()`, `replace`, and `without_middleware::<M>()` act on every entry of that type.

Inference:

- A host struct `RocMiddleware { id }` that implements `Middleware` covers all Roc middleware. `without_middleware::<RocMiddleware>()` then removes all Roc middleware from a route, not one.
- To let Roc name a built-in (`PreventRequestForgery`), the host maps a Roc tag to a hard-coded `route.without_middleware::<PreventRequestForgery>()` call. The set of built-ins is closed, so this is a `match`.
- To exclude one Roc middleware per route, the host resolves the middleware list itself and appends per route instead of per group.

### 4. Inertia

Verified.

- `inertia::render(component: impl Into<String>, props: impl IntoProps) -> Page` (`crates/http/src/inertia/mod.rs:417`). `IntoProps` is implemented for `Props` and for every `T: Serialize` (`inertia-laravel-rust-0.1.1/src/props/mod.rs:161-167`). A `serde_json::Value` object works.
- `Props::new().insert(key, impl IntoProp)`; `IntoProp` covers `Prop`, `Props`, and `T: Serialize` (`props/prop.rs:356-373`). Lazy, deferred, and merged props are functions (`inertia::lazy`, `defer`, `merge`, `optional`, `always`).
- `Page::with`, `with_status`, `flash`, `with_header` are runtime methods.
- Shared props: `trait inertia::Middleware { fn share(&self, request: &Request) -> impl Future<Output = Result<Props>> + Send; fn root_view; fn version; fn error_page(&self) -> Option<&str>; fn configure }` (`inertia/mod.rs:37`). `inertia::middleware(M)` wraps it (`:154`). `inertia::share(key, value)` adds a prop for the current request (`:441`).
- The root view is a MiniJinja template that the framework loads from disk through a loader closure (`crates/http/src/view/jinja.rs:117`, `view/finder.rs:82`).

No blocker. One host type implements `inertia::Middleware` and calls Roc in `share`.

### 5. Config and `.env`

Verified.

- `Env::from_process()` merges process variables with `./.env` at start (`crates/core/src/config/env.rs:66`). `Application::run` exports the `.env` values to the process before it starts threads (`src/foundation/console.rs:63`).
- `Env::get::<T: FromStr>(key)` and `require` read by string key (`env.rs:125`).
- `ApplicationBuilder::with_env`, `with_envs`, `replace_env`, `with_config(FnOnce(&mut Config, &Env))`.
- `Config` has typed public fields (`config.app.name`, `config.server.port`, `config.database`, ..) and a type-keyed section map: `config.set(T)`, `get::<T>()`, `section::<T>()` (`crates/core/src/config/mod.rs:341-458`). `laravel::config()` returns `Arc<Config>` inside a request or command.
- `#[config::section]` and `#[derive(Section)]` are `inventory` conveniences over `config.set` (`crates/core/src/config/section.rs`).

Limits: sections are keyed by Rust type. `Env` is only passed to config-time closures; it is not stored for request time.

Inference: the host reads the keys the Roc app declares inside `with_config`, stores them in one `RocConfig(HashMap<String, String>)` section, and serves lookups from it. Built-in sections such as `Cors` and `Database` are plain structs; the host can fill them from Roc data in the same closure.

### 6. Models and queries

Verified.

- `trait Model` requires `const META: Meta<Self>`, associated types `Key`, `Create`, `MassUpdate`, plus `Hooks + FromRow + FillTarget` (`crates/database/src/model/mod.rs:109-147`). The typed query API, relations, factories, `create!`, and `model::Users<M>` all hang off this trait. There is no dynamic model.
- Query builder, fully runtime: `db::table(impl Into<Source>)` accepts `String` (`crates/database/src/db/builder.rs:54`, `builder/expr.rs:2017`); `col(impl AsRef<str>)` (`expr.rs:25`); `filter`, `order_by`, `limit`, joins; `Values::new().set(column, value)` (`expr.rs:2038-2050`); `insert`, `insert_get_id`, `update`, `delete`, `upsert`, `count`, `exists` (`builder/execute.rs`).
- Reads return `T: FromRow` (`execute.rs:145`). `FromRow` is a public trait with one method `from_row(&AnyRow) -> Result<Self>` (`crates/database/src/db/neutral/row.rs:65`). `Builder::into_query()` returns an `AnyQuery` (`execute.rs:1071`), and `AnyQuery::select()` returns `Vec<AnyRow>` (`neutral/query.rs:242`).
- Raw SQL: `db::default_connection()?.query(sql: impl sqlx::SqlSafeStr).bind(impl Into<Value>)` (`neutral.rs:235`, `neutral/query.rs:182`). `Value` is a public enum of SQL scalar kinds plus JSON (`neutral/value.rs:47`).
- `AnyRow::column_names()` and `try_get::<T: Decode>(name_or_index)` (`row.rs:198`, `:235`). `Decode` covers integers, floats, `String`, `bool`, `serde_json::Value`, `Uuid`, `Decimal`, date and time types, and `Option<T>`.
- `AnyRow::value(..) -> Value<'static>`, which decodes a column by its database type, is `pub(crate)` (`row.rs:241`).
- `AnyRow` is a public enum over `sqlx` rows, and `laravel::db::sqlx` is re-exported.
- Transactions: `db::transaction(closure)`, `db::begin()`.

Inference:

- The host implements `FromRow` for one `RocRow` type (the `db::FromRow` derive does the same for app structs). `RocRow` reads `column_names()` and decodes each column.
- For decoding without a declared schema, the host matches on the `AnyRow` variant and uses `sqlx` type info, or copies the logic of the private `AnyRow::value`. If the Roc app declares column types, the host calls `try_get::<T>` per declared type and needs no type sniffing.
- A runtime SQL `String` must be wrapped for `SqlSafeStr` (in `sqlx`, `AssertSqlSafe`). I did not confirm the exact wrapper for the pinned `sqlx` version. `db::table` avoids the question.
- A Roc "model" becomes a table name plus a column list, on top of the query builder. Relations, factories, casts, and lifecycle hooks must be rebuilt in the host or in Roc.

### 7. Migrations and schema

Verified.

- `with_migrations(Migrations)` (`src/foundation/mod.rs:749`). `Migrations::add(Migrations)` merges sets (`crates/database/src/db/migrations.rs:85`).
- The only constructors are hidden: `Migrations::__new(build: u64, unit_tests: bool, Vec<Migration>)` (`:94`) and `Migration::__new(name: &'static str, step: Step)` (`:142`).
- `Step` is `Transaction(for<'a, 'b> fn(&'a mut AnyTransaction<'b>) -> StepFuture<'a>)` or `Connection(for<'a> fn(&'a AnyConnection) -> StepFuture<'a>)` (`:153-159`). These are `fn` pointers. A step receives no name or index, so it cannot learn which migration it is.
- `migrations!` reads the directory at compile time and includes each `.rs` file as a module (`macros/database/src/migrations.rs`).
- The schema builder itself is runtime: `tx.schema().create(impl Into<String>, FnOnce(&mut Blueprint))`, `alter`, `drop`, `rename`, `has_table` (`crates/database/src/db/schema.rs:137-199`); `Blueprint` column methods take `&str` (`schema/blueprint.rs`).
- `with_schema` is optional. Without it the framework registers `SchemaDumps::default()` (`src/foundation/mod.rs`, `register_database`), and `SchemaDumps::for_connection` falls back to reading `database/schema/<connection>-schema.{dump,sql}` under the base path (`crates/database/src/db/migrations/schema_dump.rs:57`).
- `cache::tables!()` and `queue::tables!()` expand to a `migrate` function for the framework tables (used by `example-app/database/migrations/0001_01_01_00000{1,2}_*.rs`).
- The `migrations` table is `id`, `migration`, `batch` (`migrations.rs`, `Migrator::create_table`). `Migrator` is public inside the hidden `db::migrations` module (`:170`).

Blocker: no supported way to register a migration that is a closure or that has a run-time name.

Inference, two workarounds:

1. Fixed pool. The host declares N generic functions `step::<const I: usize>` and builds `Migration::__new(leaked_name, Step::Transaction(step::<I>))` for the first K. Each `step::<I>` reads Roc migration `I` from a global table and replays it on `tx.schema()`. This keeps the built-in `migrate`, `migrate:status`, `migrate:fresh`, and `refresh_database`. It depends on hidden API and caps the migration count at N.
2. Host migrator. The host skips `with_migrations`, runs Roc migrations itself with `connection.schema()`, and writes the same `migrations` table. The host must then replace the `migrate*` commands, which hits the command blocker below.

Either way the host can run the cache and queue table migrations as ordinary host-side Rust migrations through `migrations!`, since they do not vary per app.

### 8. Console commands

Verified.

- `trait Command: clap::Parser + Send + 'static { const LONG_RUNNING; const TICKS; fn handle(self, &mut Console) -> impl Future<Output = Result<u8>> + Send; }` (`crates/console/src/console/mod.rs:168`).
- `Commands::add::<C: Command>()` is the only registration call (`:344`). It takes the `clap::Command` definition from `C::command()` and stores `run` as a `fn` pointer (`type Run`, `:299`).
- `#[command]` generates the `Command` impl and an `inventory` record (`macros/core/src/command.rs`).
- `Application::run_command` is `pub(crate)` (`src/foundation/console.rs:105`). `Application::run` takes arguments only from `std::env::args_os()` (`:44`).
- `Console` output methods (`line`, `info`, `error`, tables, prompts) are plain runtime methods (`crates/console/src/console/output.rs`).

Blocker: one Rust type per command, and no instance data reaches `C::command()` or the runner.

Inference, workarounds:

1. One host command with a dynamic name argument, for example `app roc <name> [args..]`. The host implements `clap::CommandFactory`/`FromArgMatches` by hand so `command()` reads a global registry filled before `configure()`. Roc commands then are not top-level, and `list` does not show them individually.
2. Fixed pool `RocCommand<const I: usize>` with hand-written `clap` impls that read name and arguments from a global registry, and a generated `add::<RocCommand<0>>() ..` sequence. This gives top-level names and works with `schedule.command("inspire")`.
3. The host parses argv before `Application::run()` and runs matching Roc commands itself with `configure().create()` plus `app.scope(..)` on its own runtime. This bypasses the framework's shutdown, logging setup, and `schedule.command`.

`Schedule` is runtime: `with_schedule(FnOnce(&mut Schedule, &Config))`, `schedule.command(impl Into<String>)`, `schedule.call(closure)`, then `.hourly()` and the other frequency methods (`crates/schedule/src/schedule/mod.rs:179`, `:246`). A scheduled Roc task can use `schedule.call` and avoid the command blocker.

### 9. Events, listeners, broadcast, auth

Events and listeners, verified:

- `event::dispatch<E: Send + Sync + 'static>(event)` needs no trait or derive (`crates/events/src/event/mod.rs:446`).
- `Dispatcher::listen::<E, Args, H>(listener)` stores a boxed closure per `TypeId::of::<E>()` (`:224`, `:266`). `Listener` is implemented for `Fn(Event<E>, injectables..) -> Future` closures (`:600`).
- `with_events(FnOnce(&mut Dispatcher, &Config))`.
- `#[listener]` and `#[derive(Event)]` add `inventory` records, queued-listener support, and broadcast metadata.

Inference: the host defines one `RocEvent { name: String, payload: serde_json::Value }`, registers one listener closure, and routes by `name` to Roc listeners. The framework's event fakes and queued listeners then see one event type.

Broadcast, verified:

- `Channels::private(&str, handler)` and `presence(&str, handler)` take closures; handlers use extractors like route handlers and return `bool` or `Option<Member>` (`crates/http/src/broadcast/channels.rs:136`, `:166`, `:346`).
- Anonymous broadcast is runtime: `broadcast::public/private/presence(name).send(event_name, payload: impl Serialize)` (`crates/events/src/broadcast/anonymous.rs:17-85`).
- Typed broadcast events use `trait Broadcast: __Event` with `const __NAME` (`crates/http/src/broadcast/mod.rs:180`, `:232`) and are found through an `inventory` registry keyed by `TypeId` (`crates/events/src/broadcast.rs:279`, `:321`). `broadcast_as(&self)` and `broadcast_on(&self)` are instance methods, so one host type could carry dynamic names, but the host would have to submit the hidden `__Registration` itself.

Inference: use anonymous broadcasts for Roc events. No blocker.

Auth session, verified:

- `AuthConfig::session::<P: UserProvider>()` (`crates/http/src/auth/mod.rs:525`). One session guard per application.
- `trait UserProvider { type User: Authenticatable; find; find_for_login; update_password; update_remember_token; mark_email_as_verified }` (`:336`). The default `__resolve` gets the provider from the container.
- `trait Authenticatable: Clone + Send + Sync + 'static { type Id: Serialize + DeserializeOwned + PartialEq; const LOGIN_FIELD; fn auth_id; fn auth_password; fn remember_token }` (`:257`).
- `model::Users<M>` requires `M: Model` (`src/model/users.rs`), so it is compile-time.
- `Auth<U>` extractor: `user`, `check`, `attempt`, `login`, `logout` (`crates/http/src/auth/guard.rs:379-592`).
- Auth pages (login, home, reset password, verify email) are marked by handler type through `#[laravel::auth::page(..)]` and the hidden `AuthConfig::__page::<H, T>(kind, handler, location)` (`auth/mod.rs:564`, `auth/pages.rs`). Guest redirects resolve the login URL through the handler's `HandlerId`.
- Sessions are runtime: `request.session()`, `Session::get/put/flash/..` take string keys and `serde` values (`crates/http/src/session/mod.rs:148-320`). `StartSession` is in the default `web` group.

Inference: the host writes `RocUser` (id plus a JSON attribute map, password hash, remember token) and `RocUsers: UserProvider` that query a Roc-named table with the query builder. The host then exposes `Auth<RocUser>` operations to Roc as effects. Auth pages need distinct handler types, so the host needs five dedicated named handler functions (one per page kind) that forward to Roc. `LOGIN_FIELD` and the id type are fixed at host compile time.

### 10. Container and `Inject<T>`

Verified.

- `Registrar::instance(T)`, `instance_as::<dyn Trait>(Arc<..>)`, `bind`, `bind_as`, `singleton`, `singleton_as` take values or `Fn(Container) -> Future` factories (`src/container/registrar.rs:452-629`).
- `laravel::resolve::<T>()` inside a request or command (`crates/core/src/container/mod.rs:234`); `Application::resolve::<T>()` and `Container::resolve::<T>()` elsewhere (`crates/core/src/container/services.rs:222`, `:491`).
- All bindings are keyed by `TypeId` (`services.rs`, `Slot`). There are no string keys.
- `Inject<T>` is an axum extractor and a listener/command argument type that calls the same resolver (`container/mod.rs:271-365`).
- `#[singleton]` and `#[bind]` are `inventory` conveniences over `Registrar::__service` (`src/container/registrar.rs:707`).

Inference: Roc code cannot name a Rust type, so `Inject<T>` has no direct Roc form. The host exposes each framework service that Roc needs (for example `Inspiring`, `DatabaseManager`, cache, mail) as a host effect that calls `laravel::resolve::<T>()`. Roc-defined "services" stay in Roc or in one host-side registry keyed by string.

### 11. How `Application::run()` owns the process

Verified (`src/foundation/console.rs`, `src/foundation/mod.rs:934`).

1. `ApplicationBuilder::run()` calls `try_create()`. On error it prints and returns `ExitCode::FAILURE`.
2. `Application::run()` reads `std::env::args_os()` (`console.rs:44`).
3. It returns an error if a tokio runtime is already active (`:53`). The message says to use `Application::serve` inside a runtime.
4. It exports the `.env` variables to the process environment with `unsafe` `set_var` semantics, before any thread starts (`:63`).
5. It installs logging (`init_logging`).
6. It creates a multi-thread `tokio::runtime::Runtime::new()` and `block_on`s the command (`:76`).
7. `run_command` boots the app, inserts `serve` when no command name is given (`default_to_serve`, `:342`), and dispatches through `Commands::run` (clap).
8. The `serve` command binds a `TcpListener` on `config.server.host:port` (or `--host`/`--port`), starts ticks, and runs `axum::serve` with graceful shutdown on signals (`src/foundation/commands.rs`, `console.rs` `serve_on`).
9. After the command, `finish` waits for background work up to `server.shutdown_timeout`, runs shutdown ticks, and closes database pools. Then the runtime shuts down with a 1 s timeout.

Alternatives for a host that wants its own runtime (verified to exist): `Application::serve(address)` (`console.rs:192`), `Application::into_router()` plus `boot()` (`mod.rs:327`), `Application::scope(async closure)` (`mod.rs:174`), `ApplicationBuilder::create()`/`try_create()`.

Inference for the Roc host:

- The host `main` is synchronous. It calls Roc once to get the app description, builds the `ApplicationBuilder`, and returns `configure().run()`.
- Roc handlers run on tokio worker threads. Handler closures must be `Clone + Send + Sync + 'static`, so the Roc closure handles must be shareable across threads. A long synchronous Roc call blocks a worker thread.
- Builder closures run on the main thread before the runtime starts, so the Roc "describe app" call needs no async.

### 12. How the command line is built

Verified.

- App commands are part of the framework library and compile into the app binary. `example-app/src/main.rs` is `app::configure().run()`. Built-in commands are registered by framework providers with `commands.add::<..>()`: `serve`, `route:list`, `key:generate`, `list`, `help` (`src/foundation/commands.rs:22-26`); `make:migration`, `migrate`, `migrate:fresh`, `migrate:status`, `schema:dump`, `db:seed` (`src/db/commands.rs`, `src/db/seed.rs`); `queue:*`, `schedule:*`, `workflow:*`, `search:*`, `reverb:start` in their crates.
- The parser is `clap`, re-exported as `laravel::console::clap`. The root command is built at run time from the registered set (`crates/console/src/console/mod.rs`, `CommandsInternals::definition`).
- The `laravel` executable is a separate tool. It is not in the framework repository. `docs/installation.md` says an installer script puts it in `~/.laravel/bin`, and that it "creates new applications and runs your application's commands". `docs/development.md` says `cargo run -- <command>` is the equivalent when the CLI is absent. `laravel new` and `laravel dev` have no matching command in the framework source, so the CLI implements them.

Inference: `laravel <command>` builds and runs the app binary with the given arguments. I did not see the CLI source. For the Roc platform, the compiled host-plus-app binary is the command line; `laravel dev` (cargo watch and rebuild) will not apply as is.

## Blockers, ranked

1. **Models** (`Model::META`, associated types). No runtime path. Design the Roc data layer on `db::table` and raw rows. Everything that depends on `Model` goes with it: `model::Users`, relations, factories, route-model binding, `create!`.
2. **Console commands** (`Commands::add::<C>()`, `fn`-pointer runner). Needs a pool of generic command types or a single dispatcher command.
3. **Migrations** (`Step` is a `fn` pointer, hidden constructors, `&'static str` names). Needs a pool of generic step functions on hidden API, or a host-owned migrator.
4. **Seeders** (`inventory` only). Run seeding as a Roc command.
5. **Type-keyed identity** for routes, middleware, events, services, config sections. Not a hard stop, but named routes, URL generation, `route:list` output, per-middleware exclusion, and auth pages need host-side tables or dedicated host functions.
6. **Hidden API risk**. Workarounds 2 and 3 use `#[doc(hidden)]` items (`Migrations::__new`, `__Migration::__new`, `__Step`). The framework is at `0.1.x`; these can change without notice.

## Not checked

- No host code was compiled. Each "Inference" above needs a prototype.
- `sqlx` version and the exact `SqlSafeStr` wrapper for runtime SQL strings.
- Validation (`Valid<T>`, `#[laravel::input]`), queues and jobs, mail, notifications, workflows, policies. `example-app` does not use them outside tests.
- The `laravel` CLI source.
- A full diff of 0.1.5 against 0.1.6.
