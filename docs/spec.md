# Spec: a Roc platform over Laravel Rust

This spec describes a Roc platform whose Rust host wraps `laravel-rust`. It also describes the Roc
API with which a developer authors a Laravel-style web application.

The spec is complete for one purpose. A developer can re-author `example-app` in Roc with zero
Rust. Part 2 gives each file of that app.

## Verdict

**Go.** A Roc app with zero Rust can do every job that `example-app` does through a host that
wraps `laravel-rust` 0.1.6. The platform repository builds that host, and `example-app` runs on it
on sqlite and on Postgres. Section 24 gives the proof of each part.

The cost is the thread hop between tokio and Roc. It costs 13% to 16% of native throughput on a
route with no database call. One database write hides it.

## How to read this spec

- Part 1 is for the app developer: the toolchain, the app root, the bootstrap file, and each
  platform module.
- Part 2 is `example-app` in Roc, file by file.
- Part 3 is for the platform developer: the host, its bridge rule, its pools, and its hidden API.
- Part 4 is the proof status, the limits, and the scope.

Each decision has one source of detail. The spec gives the rule and points at the source:

- `docs/adr/` holds the 15 decision records (ADR 0001 to ADR 0015).
- `docs/research/` holds the six research reports.
- `prototype/*/README.md` holds the proof of each prototype. Each prototype is on its own
  branch, `prototype/<name>`, at the path `prototype/<name>/`.
- `GLOSSARY.md` holds the terms. The spec uses them with the same meaning.

The spec names a version where it matters: Roc 0.1.0, `laravel-rust` 0.1.6, rustc 1.100.1, arm64
macOS.

---

# Part 1: the app developer

## 1. Principles

These rules decide every name and shape in the API.

1. **Laravel decides what the developer sees.** Names, the file tree, and the call shape are
   Laravel's. Roc decides the mechanism: purity, tags and records in place of strings, `Try` and
   `?` for errors, and no ambient mutable state.
2. **The fixed surface is what both ports kept.** The Rust port and the Go port both kept the
   vocabulary, the route files, the router API, the command names, the schema names, `.env`
   config, and the directory layout. Where the ports differ, the Rust port's names win.
3. **Names are Laravel names in Roc casing.** `Route.get`, `Schema.create`, `foreign_id`,
   `migrate:fresh`. An effectful function adds `!` and nothing else.
4. **A subsystem call has no context argument.** It reads `<Subsystem>.<verb>!`, such as
   `Session.get!("status")`. The request is an explicit handler argument.
5. **A collection is a list. One item is a fluent chain.**
   `[Route.get("/", Welcome.show!), Route.fallback(not_found).without_middleware(PreventRequestForgery)]`.
6. **The app is data.** `main.roc` exports one pure `Application` value. The host reads it one time
   at start and is the only driver (ADR 0001).
7. **Registration is explicit.** Roc has no discovery. Each route list, middleware, command,
   migration, listener, and test is in a field of the one bootstrap file.
8. **A zero-argument effect takes `()`.** `Laravel.version!()`, `Config.app!()`,
   `Timestamp.now!()`, `Inspiring.quote!()`.

Source: the fidelity rules (twelve rules), `docs/research/idiom-translation-prior-art.md`, and
ADR 0001.

## 2. Toolchain and commands

The app developer installs Roc 0.1.0, Node, and Rust. Rust is necessary only to build the host one
time for each platform version.

1. Clone the platform repository next to the app.
2. Run `./build.sh` in the platform repository. The first build takes about 85 s.
3. Name the platform in the app header by a relative path:
   `app [application] { pf: platform "../roc-laravel/platform/main.roc" }`.

The developer runs every command from the app root.

| Job | Command |
| --- | --- |
| Serve during development | `roc main.roc serve`, and `npm run dev` in a second terminal |
| Run any framework command | `roc main.roc migrate`, `roc main.roc route:list`, `roc main.roc db:seed` |
| Run an app command | `roc main.roc inspire` |
| Check the app | `roc check main.roc` |
| Run the pure tests | `roc test main.roc` |
| Run the feature tests | `roc main.roc test` |
| Format | `roc fmt` |
| Build the executable | `roc build main.roc --output=app`, then `./app serve` |

Rules:

- `roc check main.roc` is the gate. `roc build` writes an executable for a broken app, and that
  executable stops at start with the same message.
- `roc main.roc -- route:list` does not work. Write `roc main.roc route:list`.
- The app executable is the only entry point. The spec does not support the `laravel` CLI.
- Later, CI can make prebuilt host binaries, so that an app developer needs only Roc. This is
  intent only.

## 3. The app root

The app root is one flat directory. It has no `src/` and no `Cargo.toml`.

```
main.roc                     the bootstrap file
routes/                      Web.roc, Api.roc, Channels.roc
http/handlers/               one file per handler group
http/middleware/             one file per middleware
config/                      one file per config section: Cors.roc, Database.roc, Services.roc
console/                     one file per command: Inspire.roc
models/                      one file per model: User.roc
events/                      one file per event: ExampleEvent.roc
listeners/                   one file per listener group: Example.roc
database/migrations/         M<timestamp>_<name>.roc files and Migrations.roc
database/seeders/            DatabaseSeeder.roc
database/schema/             the schema dump, if there is one
tests/                       one file per resource, and Tests.roc
resources/  public/  storage/   unchanged from a Laravel app
package.json  vite.config.ts  tsconfig.json   unchanged
.env  .env.testing
```

File rules:

- A file has the Laravel name with a capital first letter: `routes/Web.roc`,
  `http/handlers/Welcome.roc`, `models/User.roc`.
- A file must define a nominal type with the file's name. A file of values only uses the line
  `Web := [].{ ... }`.
- A migration file has an `M` prefix, because a module name cannot start with a digit:
  `M0001_01_01_000000_create_users_table.roc`.
- Two files with the same name in different directories need `import ... as`. For example,
  `tests/Welcome.roc` and `http/handlers/Welcome.roc`.
- The host reads `.env`, `resources/`, and `public/` from the working directory.

The app `.gitignore` keeps `/node_modules`, `/.vite`, `/public/build`, `/public/hot`,
`/bootstrap/ssr`, and `.env`. It adds `/app`, the built executable. It drops `/target` and
`/.cargo/config.local.toml`.

## 4. The bootstrap file and the Application

`main.roc` exports `application : Application`. `Application` is a nominal record with defaulted
fields. The app writes it as one literal and names the type, so that the defaults apply.

| Field | Type | Default | Laravel source |
| --- | --- | --- | --- |
| `routing` | `Application.Routing` | no routes | `with_routing` |
| `routing.web` | `List(Route)` | `[]` | `routing.web(..)` |
| `routing.api` | `List(Route)` | `[]` | `routing.api(..)`, prefix `/api` |
| `routing.channels` | `List(Channel)` | `[]` | `routing.channels(..)` |
| `routing.health` | `Str` | `""`, no health check | `routing.health("/up")` |
| `middleware` | `Application.Groups` | no app middleware | `with_middleware` |
| `middleware.global`, `.web`, `.api` | `List(Middleware.Operation)` | `[]` | `middleware.web(..)` |
| `config` | `Application.Sections` | the `laravel-rust` defaults | `#[config::section]` |
| `config.cors` | `Config.Env -> Config.Cors` | framework default | `config/cors.rs` |
| `config.database` | `Config.Env -> Config.Database` | framework default | `config/database.rs` |
| `auth` | `Auth.Guard` | `Auth.none` | `with_auth` |
| `migrations` | `List(Migration)` | `[]` | `with_migrations` |
| `seeder` | `{} => Try({}, Laravel.Error)` | does nothing | `#[seeder(default)]` |
| `commands` | `List(Command)` | `[]` | `#[command]` |
| `schedule` | `List(Schedule)` | `[]` | `#[schedule::tasks]` |
| `events` | `List(Event)` | `[]` | `#[listener]` |
| `tests` | `List(Test)` | `[]` | `#[laravel::test]` |

The app has no `models` field. The platform knows a model only when a query names it (ADR 0010).
The app has no schema field. The framework reads the schema dump from its default path.

Boot runs no app effect. A value that depends on `.env` is a pure function of the Env, which the
host runs.

## 5. The Application check and the start checks

### The Application check

The platform runs a pure check on `application` in a top-level constant of `platform/main.roc`.
The app writes nothing for it.

- `roc check main.roc` fails with `compile time crash` and the message. The exit code is 1.
- The same check stops the app at start with `[ROC CRASHED]` and the same message.
- The compiler points at `platform/main.roc`. So each line of the message names the item.

The check collects every problem into one message. Line 1 is a count. Each later line starts with
`- ` and names the group, the method, the URI, and the name:

```
The Application has 2 problems.
- web: GET /users and api: GET /api/users both have the name "users.index"
- the command "make thing" has a space in its name
```

The check reports these rules. No rule has a Rust copy. The label of a route is `web: GET /users`,
`api: GET /api/users`, or `web: fallback`. Other items have a position label, such as `command 2`.

| Item | Rule |
| --- | --- |
| Route | A name is empty. A name occurs twice, across `web` and `api`. A fallback route has a name. The app has more than 1,024 routes. A route has `Authenticate` or `RedirectIfAuthenticated` and no session: it is an `api` route, or it excludes `StartSession`. A route has `AuthenticateToken` and the app has no token guard. A route named `login`, `dashboard`, or `home` is not a `GET` or `ANY` route. |
| Command | A name is empty, has a space, or occurs twice. The app has more than 256 commands. |
| Migration | A name is empty or occurs twice. The app has more than 1,024 migrations. |
| Event | The event of a listener has an empty name. An event exists only through its listeners, so the check reads the name from each listener. |
| Channel | A name is empty or occurs twice. |
| Test | A name is empty or occurs twice. |

The lines of these rules have these forms:

```
- command 3 has an empty name
- the command "make thing" has a space in its name
- command 1 and command 4 both have the name "inspire"
- listener 2 listens to an event with an empty name
- channel 2 has an empty name
- channel 1 and channel 3 both have the name "orders"
- web: fallback has the name "missing"; a fallback route cannot have a name
- api: GET /api/notes has the route middleware Authenticate, which needs the session of the web group
- api: GET /api/me has the route middleware AuthenticateToken, and the app has no token guard: add one with Auth.session(...).token(...)
- web: POST /login has the name "login", so it must be a GET or ANY route
```

### The start checks

The host makes these checks at start, because they need Laravel or the Env. Each uses the same
line form.

- A command name equals a framework command name, such as `serve`. The host also treats `test` as a
  framework name. The line is `the command "serve" has the name of a framework command`.
- A schedule item names an unknown command. The framework makes this check.
- A framework section has a missing variable. The framework validation makes this check.
- A URI has a syntax error. The framework owns the URI grammar.
- The model of the session guard has no `email`, `password`, or `remember_token` column.
- The three pool bounds (routes, commands, and migrations), as a plain assertion. Each host pool size
  and its Roc check limit name each other in a comment.

A typing error in a route name inside `Url.route!` or `Redirect.route` is a failure at run time,
not a check.

## 6. Handlers, errors, and responses

### The handler type

A handler states its outcome type (ADR 0002, ADR 0024):

```roc
Route.Handler(out) : Request => Try(out, Laravel.Error)
Route.get : Str, Route.Handler(out) -> Route where [out.to_response : out -> Response]
```

- `out` is `Inertia.Page`, `Redirect`, or `Response`. Each has a `to_response` method.
- Use the narrowest type: `Inertia.Page` for a page, `Redirect` for a redirect. A handler with two
  outcomes, or a JSON or text body, returns `Response`. It calls `.to_response()` on a page or a
  redirect.
- `get`, `post`, `put`, `patch`, `delete`, `any`, and `fallback` take the same handler type. Each
  calls `to_response` on the success value. The route stores `Route.Handler(Response)`, so one
  `List(Route)` holds every outcome type. The host ABI does not change.
- A success value with no `to_response` is a compile error.

```roc
show! : Request => Try(Inertia.Page, Laravel.Error)
store! : Request => Try(Redirect, Laravel.Error)
either! : Request => Try(Response, Laravel.Error)
either! = |request| if request.path() == "/done" { Ok(Redirect.to("/").to_response()) } else { Ok(Inertia.render("Form", {}).to_response()) }
```

A handler that does not read the request still takes it: `|_request|`. An inline lambda is legal
in a route, and needs no annotation: `Route.get("/", |_request| Ok(Redirect.to("/notes")))`.

### The error union

`Laravel.Error` is a closed tag union alias, not a nominal type:

```roc
Error : [Abort(U16), MissingEnv(Str), Framework(Failure)]
```

- `Abort(status)`: the host calls `laravel::abort(status)`, and Laravel picks the form.
- `MissingEnv(name)`: a required variable of an app-owned config section is missing. The host
  renders it as the framework failure `Error::msg("missing env NAME")`, with status 500.
- `Framework(failure)`: a framework error inside a hosted effect. The host renders it as Laravel
  does. An app can pass it up and cannot read it.

`Laravel.Failure :: [Host(U64), Message(Str)]` is opaque. `Host(handle)` holds a host handle to the
original Laravel error. `Message(text)` is a failure that the platform finds in Roc, such as a row
that does not decode. An app cannot construct a tag or match on a failure. Roc 0.1.0 has no private
method, so `Failure.from_host`, `Failure.from_message`, and `Failure.to_host` are visible to an app.
Only the platform calls them.

Because the alias is closed, `?` passes the narrower error union of each effect with no
conversion. An app's own error tag cannot leave a handler. Convert it where it occurs:

```roc
reserve!(id) ? |OutOfStock| Abort(409)
```

`Laravel.abort : U16 -> Try(Response, [Abort(U16)])` works as a whole body and inside a body:

```roc
Route.fallback(|_request| Laravel.abort(404))
if !allowed { Laravel.abort(403)? }
```

The success type is `Response`, because a generic one leaves `out` unresolved in the fallback
above. A `Page` or `Redirect` handler returns `Err(Abort(404))` as its whole body.

A Roc `crash` is not contained. The host reports the message and the route through the Laravel
reporter, and ends the process. `Try` is the only recoverable path.

### The request

`Request` is an immutable snapshot that the host builds before the call. It has pure accessors
with the Rust port's names.

| Accessor | Type |
| --- | --- |
| `request.method()` | `Str` |
| `request.path()` | `Str` |
| `request.header(name)` | `Try(Str, [NotFound])` |
| `request.route(name)` | `Try(Str, [NotFound])`, a route parameter |
| `request.input(name)` | `Try(Str, [NotFound])`, as Laravel `input`: a value of a form-urlencoded body or a JSON object body, then of the query string. `Request.input` reads the transformed input, after `TrimStrings` and `ConvertEmptyStringsToNull`. A value has no leading or trailing whitespace, except `password`, `password_confirmation`, and `current_password`. An empty value reads as `Err(NotFound)`, as Laravel `input` returns `null`. A JSON value that is a string, a number, or a bool comes as text. A body larger than the 2 MB `LimitBody` gives 413 before the handler runs. A middleware sees only the query string. |

The request has no setter, no `session()`, and no `user()`. State outside the request message is
a subsystem effect.

`request.model!(name) : Try(a, Laravel.Error)` is route model binding (ADR 0023). It reads the
route parameter `name`, parses it as an `I64` key, and calls `Model.find_or_fail!`. It is pure Roc
and takes the model from its result type, so the taught form annotates the line before it.

```roc
note : Note
note = request.model!("note")?
```

- A key that is not an `I64`, such as `/notes/abc`, gives `Abort(404)`.
- A key that finds no row gives `Abort(404)`.
- A route with no parameter `name` gives `Framework(failure)`, a 500 that names the parameter.
- A type without `table` and `parser_for` is a compile error at the call.
- The key is the `id` column only. A second call for the same parameter queries again.

### Validation

`request.validate!() : Try(form, Laravel.Error)` validates the request input with the rules of an
input type (ADR 0025). An input type is a nominal record in `http/requests/`. Its method block has
`parser_for : _`, a `rules` method that returns the rule set, and an `authorize!` method that says
who may submit the input. The taught form annotates the line before the call with the input type.

```roc
StoreNote := { title : Str, body : Nullable(Str) }.{
	parser_for : _

	rules = || { title: [Required, String, Max(255)], body: [Nullable, String] }

	authorize! : Request => Try({}, Laravel.Error)
	authorize! = |_request| Ok({})
}
```

```roc
form : StoreNote
form = request.validate!()?
```

- `validate!` runs `authorize!` before the rules. An `Err` from `authorize!`, such as the 403 of
  `Auth.authorize!` or the unauthenticated error of `Auth.id!`, leaves before any rule runs.
- A type without `parser_for`, `rules`, or `authorize!` is a compile error at the call.
- An `authorize!` that calls an effect needs its annotation.

`request.validate_with!(rules) : Try(form, Laravel.Error)` validates the request input with an
inline rule set (ADR 0020). It does not authorize. The annotation is a plain record.

```roc
form : { title : Str, body : Nullable(Str) }
form = request.validate_with!({ title: [Required, String, Max(255)], body: [Nullable, String] })?
```

The rule set is a record. Each field holds a list of `Rule` tags, as the Laravel rules array does.

`Rule` is the closed union `[Required, Nullable, String, Email, Max(U64), Min(U64), Confirmed,
Unique(Str, Str)]`. The host maps each tag to one `laravel-rust` rule.

| Tag | Laravel rule | `laravel-rust` rule |
| --- | --- | --- |
| `Required` | `required` | `Rule::required()` |
| `Nullable` | `nullable` | `Rules::nullable(field)` |
| `String` | `string` | `Rule::string()` |
| `Email` | `email` | `Rule::email()` |
| `Max(n)` | `max:n` | `Rule::max_length(n)`. No numeric rule exists yet, so `Max` measures a string. |
| `Min(n)` | `min:n` | `Rule::min_length(n)` |
| `Confirmed` | `confirmed` | `Rule::confirmed()`. It reads `<field>_confirmation`. |
| `Unique(table, column)` | `unique:table,column` | `Rule::unique_in::<String>` for a text value, `Rule::unique_in::<i64>` for a number value. It queries the default connection. |

- The input is the transformed input, after `TrimStrings` and `ConvertEmptyStringsToNull`. It is
  the query, with the form or JSON body over it, as Laravel `all()`.
- A failed rule returns the `laravel-rust` `InvalidInput` as `Framework(failure)`. Let it leave
  through `?`. The framework renders it with no Roc code:
  - A request that expects JSON gets 422 and `{ message, errors: { field: [messages] } }`.
  - A browser form gets a redirect back with the errors and the old input in the session. The old
    input has no `password`, `password_confirmation`, or `current_password`.
  - The next Inertia page gets the `errors` prop with the first message of each field, such as
    `{ title: "The title field is required." }`.
- A pass reads each field of the rule set that has a value in the input into `form`, as Laravel
  `validated()` does. A field type is `Str`, `Nullable(Str)`, an integer type, `Dec`, or `Bool`.
  An integer or a `Dec` also reads from text, because a form body sends text.
- A `Nullable` field that is absent or `null` reads as `Null`. `body: ""` with `[Nullable, String]`
  reads as `Null`.
- A `form` field with no rule gives `Framework(failure)` with a message that names the field. Roc
  cannot compare the fields of two records at compile time.
- A rule set that is not a record of tag lists, an unknown tag such as `Requird`, or `Max(2.5)`
  gives `Framework(failure)` with a message that names the field. The rule set has one level of
  fields.
- `validate!` and `validate_with!` outside a route handler or a middleware give `Framework(failure)`.
- The rule set encodes as fields in record order, which Roc sorts by name. The first failed field
  in that order gives the JSON `message`.
- Nested fields, wildcard paths, custom messages, labels, named error bags, `Unique` `ignore`, and
  the other `laravel-rust` rules do not exist yet. The app cannot read the errors or the old input.

### The response

`Response`, `Inertia.Page`, and `Redirect` are pure data. A constructor returns a bare value, so
a handler wraps it: `Ok(Inertia.render(..))`. `Page` and `Redirect` hold a `Response`, and their
modifiers change it (ADR 0024).

| Constructor or modifier | Result |
| --- | --- |
| `Response.json(value)` | A `Response` with a JSON body. `value` satisfies `Json.Encodable([])`. |
| `Response.text(text)` | A `Response` with a plain text body. |
| `Inertia.render(component, props)` | An `Inertia.Page`. See section 7. |
| `Redirect.to(path)` | A `Redirect` to a path. |
| `Redirect.route(name, params)` | A `Redirect` to a named route. The host resolves the URL. |
| `Redirect.intended(name, params)` | A `Redirect` to the page that `Authenticate` kept, else to the named route. See section 11. |
| `.status(code)` | Sets the status. On a `Response`, a `Page`, or a `Redirect`. |
| `.header(name, value)` | Sets a header. It replaces each header with the same name, in any case. On a `Response`, a `Page`, or a `Redirect`. |
| `.flash(key, value)` | Adds a page flash entry. `value` satisfies `Json.Encodable([])`. A second `.flash` of the same key replaces the value. On a `Response`, a `Page`, or a `Redirect`. |
| `.to_response()` | The `Response` of a `Page` or a `Redirect`. On a `Response`, the same value. |
| `response.find_header(name)` | `Try(Str, [NotFound])`, the first value of a header. Names match in any case. |

`Response.inertia` and `Response.redirect_*` are the constructors that `Inertia.render` and
`Redirect` use. They are public because they are in another module. An app does not call them.

`response.status` and `response.headers` are the fields that a middleware reads. `headers` is a
`List({ name : Str, value : Str })`.

The page flash (ADR 0022):

```roc
Response.flash : Response, Str, a -> Response where [a.Json.Encodable([])]
```

- `Redirect.route("notes.index", {}).flash("toast", { type: "success", message: "Saved." })`
  puts the value in the `flash` field of the next Inertia page, not in its props.
- `Inertia.render(..).flash(key, value)` puts the value in the `flash` field of that page.
- The page flash lasts for one page. The page after it has no entry.
- `response.page_flash` is a `List({ key : Str, value : Str })`. Each `value` is JSON text. The
  list keeps the order of the first `.flash` of each key.
- The host calls `laravel-rust` `inertia::flash(key, value)` for each entry, in list order, before
  it builds the framework response.
- A page flash on a route without the Inertia middleware is `Framework(failure)`, so the request
  gives a 500.
- The page flash is not the session flash. `Session.flash!` writes a session key for the next
  request.

JSON rules for `Response.json`, props, session values, and event payloads:

- A plain record is the JSON form. The field name is the key, unchanged: `{ laravelVersion: .. }`.
- An `F32` or `F64` field is a compile error. Use `Dec` or an integer type.
- An unsuffixed number literal is a `Dec` and encodes as `1.0`. Write `1.U64` for `1`.
- A nominal type is JSON only if it defines `encoder_for`.
- Tags, tuples, and `Dict` keep the builtin `Json` form. For `null`, use `Nullable`.

### Routes and route names

```roc
Route.get("/", Welcome.show!).name("welcome")
Route.fallback(|_request| Laravel.abort(404)).without_middleware(PreventRequestForgery)
```

- `Route.get`, `post`, `put`, `patch`, `delete`, and `any` take the same form.
- `.name(name)` gives an optional dotted string name. A second `.name` replaces the first.
- `.without_middleware(tag)` takes a `Middleware.BuiltIn` tag only. ADR 0004 gives the reason: an
  app middleware has no identity, so a route cannot exclude it.
  `Middleware.BuiltIn : [EncryptCookies, PreventRequestForgery, StartSession]`.
- `.middleware(tag)` adds a route middleware after the tags that the route already has.
  `Route.group(tags, routes)` is pure. It adds the tags before the tags that each route already
  has, so an outer group runs first. Both remove a duplicate tag and keep the first, as Laravel
  `unique()` does. ADR 0018 gives the design.
  `Middleware.RouteBuiltIn : [Authenticate, AuthenticateToken, RedirectIfAuthenticated]`. A route cannot add a
  `Middleware.BuiltIn` tag, and cannot exclude a `Middleware.RouteBuiltIn` tag.
- Route middleware runs after the group middleware, so `StartSession` runs before `Authenticate`.
- `Authenticate` sends a guest to the route named `login`. A request that expects JSON, or any
  request in an app with no `login` route, gets 401.
- `RedirectIfAuthenticated` sends a logged-in user to the route named `dashboard`, else to the
  route named `home`, else to `/`.
- The host marks these routes as the login and home pages from their names. The app writes no
  mark. The marks use the doc-hidden `AuthConfig::__page`.

```roc
routes = [
	Route.group([RedirectIfAuthenticated], [
		Route.get("/login", AuthenticatedSession.create!).name("login"),
		Route.post("/login", AuthenticatedSession.store!),
	]),
	Route.group([Authenticate], [
		Route.get("/notes", Notes.index!).name("notes.index"),
	]),
].join()
```

- The host replaces `route:list`. It prints `Method | URI | Name`. A Roc route with no name shows
  `Closure`. `--json` adds `name`.

URL building (ADR 0006):

- `Url.route!(name, params) : Try(Str, Laravel.Error)`. The parameters are a plain record. A field
  that matches no placeholder becomes a query string value.
- `Url.to!(path) : Str` returns the absolute URL of a path.
- An unknown name or a missing parameter is `Framework(failure)`.

## 7. Inertia, middleware, and session

### Inertia

```roc
Inertia.render : Str, props -> Inertia.Page where [props.Json.Encodable([])]
Inertia.middleware : Inertia.Options(props) -> Middleware
Inertia.Options(props) : { share! : Request => Try(props, Laravel.Error), error_page : Str }
```

- The props must encode as a JSON object. `Inertia.render("About", {})` is a page with no props.
- A page prop wins over a shared prop with the same key.
- `error_page: "Error"` names the page component for an HTTP error. An empty string means the
  framework error views. The field has no default, because Roc 0.1.0 allows `??` only in a nominal
  record, and the app writes the options as a plain record.
- The framework calls `share!` a second time only when a page render fails. A 404 in the `web`
  group renders the error page with the props of the first call.
- The Inertia middleware must be in the `web` group. `Inertia.render` outside it is a 500.
- Each page keeps its hand-written TypeScript `interface Props`.

### Nullable

The builtin `Json` writes no `null` for a tag. So the platform type `Nullable(a)` has the tags
`Null` and `Value(a)`, and encodes as `null` or the bare value (ADR 0007).

- `Nullable.from_try` maps `Ok(x)` to `Value(x)` and any `Err` to `Null`.
- A bare `Null` needs a type annotation when the compiler cannot infer `a`.
- `Nullable` is also the column type for a nullable column.

### Middleware

```roc
handle! : Request, Next => Try(Response, Laravel.Error)
handle! = |request, next| Ok(next.run!(request))
```

- `Middleware.new(handle!)` makes an app middleware. `Middleware.append(m)` is the one operation
  on a group.
- `next.run!(request)` returns a plain `Response`. A downstream error arrives as a response with an
  error status.
- A middleware reads the status and headers of the response from `next.run!` with
  `response.status`, `response.headers`, and `response.find_header(name)`. It changes them with
  `.status(code)` and `.header(name, value)`. It cannot read or change the body.
- The response from `next.run!` has the body tag `Downstream`. The host holds the body. The
  headers that the middleware returns replace the headers of the held response, so a repeated
  header such as `set-cookie` stays repeated.
- The host continues with the original request after `next.run!(request)`.

### Session

Only a request in the `web` group has a session.

| Effect | Type |
| --- | --- |
| `Session.get!(key)` | `Try(a, [NotFound])`, `a` satisfies `Json.Parseable([InvalidJson(Str)])` |
| `Session.has!(key)` | `Bool`, true for a value that is not null |
| `Session.put!(key, value)` | `Try({}, Laravel.Error)` |
| `Session.flash!(key, value)` | `Try({}, Laravel.Error)` |
| `Session.forget!(key)` | `Try({}, Laravel.Error)` |

- A key is a plain `Str` with dot notation. A value is any JSON value.
- The caller's annotation selects the decoded type of `get!`.
- A missing key, a wrong type, and a request with no session all give `NotFound`. `NotFound` is
  not in `Laravel.Error`, so a bare `?` does not compile and the app must decide.
- A write with no session is `Framework(failure)`. The failure holds an `Error::msg`, not the
  framework's own error, because `session::missing()` is not public.

## 8. Config and the Env

A section is a pure function of the Env, one file per Laravel config file (ADR 0003).

```roc
sentry : Config.Env -> { dsn : Nullable(Str) }
sentry = |env| { dsn: Nullable.from_try(env.get("SENTRY_DSN")) }
```

The Env:

- The host reads the Env one time at start, from the process and from `./.env`.
- `env.get(key) : Try(Str, [Missing])`, `env.get_or(key, default) : Str`,
  `env.require(key) : Try(Str, [MissingEnv(Str)])`.
- Typed forms: `bool`, `bool_or`, `require_bool`, `u64`, `u64_or`, `require_u64`. `bool` and `u64`
  give `Missing` for a value that does not parse. The `require_*` forms then give `MissingEnv(key)`.
- `Config.Env.from_pairs(pairs)` builds an Env for an `expect`.

Reads:

- `Config.get!(Services.sentry)` returns the typed app-owned section. The function is the key.
- A section with a required variable returns a `Try`. `Config.get!(Services.sentry)?` then gives
  `MissingEnv(name)` at the first read.
- `Config.app!()` returns `Config.App`, a record with `name`, `env`, `debug`, and `url`.
- No effect returns the Env or one variable. `Config.get!` is the only door.

Framework sections:

- `config.cors` returns `Config.Cors`, a record with defaulted fields: `paths`, `methods`,
  `origins`, `origin_patterns`, `headers`, `exposed_headers`, `max_age`, `credentials`.
  `Config.Allowed : [Any, Only(List(Str))]`. `max_age : [NoMaxAge, Seconds(U64)]`, with the default
  `NoMaxAge`.
- `config.database` returns `Config.Database`, an opaque list of steps that the host replays:
  `Config.Database.from_env(env).add_connection(name, Config.Connection.new(url)).apply_env(env)`.
  An app cannot read its fields.
- Every other framework section keeps its `.env` default and has no Roc API.

The platform types are nested in the one `Config` module, because an app module named `Cors`
cannot import a platform module named `Cors`.

## 9. Models and queries

### The model

A model is a nominal record that states its table (ADR 0010):

```roc
User := { id : I64, name : Str, .. }.{
	parser_for : _
	table = || "users"
}
```

- `parser_for : _` asks the compiler for the function that reads a `User` from a row.
- `table = || "users"` is a zero-argument function, because a `where` clause can require only a
  function.
- The primary key is the column `id`.
- Column types: `I64`, `Str`, `Timestamp`, `PasswordHash`, `RememberToken`, and `Nullable(a)`.
- A write through a model fills `created_at` and `updated_at` by field name.

Hidden columns: a model with a hidden column has no `encoder_for`, so it cannot be a prop. It has a
method, by convention `to_props`, that returns the visible record. A model with no hidden column
adds `encoder_for : _` and is a prop as it is.

The three derive lines:

| Line | Gives |
| --- | --- |
| `parser_for : _` | The type reads from a row, a session value, or an event payload. |
| `encoder_for : _` | The type writes to JSON, props, or an event payload. |
| `is_eq : _` | `==` on the type. |

### The model verbs

A model takes a verb with a forwarding entry of two lines (ADR 0012). The annotation line is
required.

```roc
find! : Model.Find(User)
find! = Model.find!
```

| Verb | Forwarding type | Result |
| --- | --- | --- |
| `User.find!(id)` | `Model.Find(User)` | `Try(Try(User, [NotFound]), Laravel.Error)` |
| `User.find_or_fail!(id)` | `Model.FindOrFail(User)` | `Try(User, Laravel.Error)`, `Abort(404)` for no row |
| `User.first_where!(filter)` | `Model.FirstWhere(User, _)` | `Try(Try(User, [NotFound]), Laravel.Error)` |
| `User.create!(fields)` | `Model.Create(User, Fillable)` | `Try(User, Laravel.Error)` |

- The first `?` on a read passes a failure up and leaves `Try(User, [NotFound])`.
- A filter is a plain record. Several fields mean AND. Write `{ email: email }`. The form
  `{ email }` is a block in Roc, not a record.
- The `create!` annotation states the fillable columns. A wrong or missing field is a compile
  error. The model states them one time, as `Fillable`.
- Every database failure is `Framework(failure)`. An app cannot tell a unique violation from a
  lost connection.
- A write fires no model event.
- `Hash.make!(text) : Try(PasswordHash, Laravel.Error)`. A hash is explicit:
  `password: Hash.make!("password")?`.

### The query chain

A model starts a query chain with one more forwarding entry (ADR 0016):

```roc
query : Model.Query(Note)
query = Model.query
```

`Note.query()` returns a `Query(Note)` value. Each step is a pure function that returns a new
`Query(Note)`. A read verb ends the chain and runs it as one effect. The call needs no annotation:

```roc
notes = Note.query().filter({ user_id: user_id }).latest().limit(15).get!()?
```

| Step | Laravel | Adds |
| --- | --- | --- |
| `filter(record)` | `where([...])` | One equality for each field. The conditions join with AND. |
| `filter_by(column, operator)` | `where($column, $op, $value)` | One condition with an operator tag. |
| `latest()` | `latest()` | `order by created_at desc` |
| `oldest()` | `oldest()` | `order by created_at asc` |
| `order_by(column)` | `orderBy($column)` | An ascending order. Each order adds to the earlier orders. |
| `order_by_desc(column)` | `orderByDesc($column)` | A descending order. |
| `limit(n)` | `limit($n)` | At most `n` rows. `n` is a `U64`. |
| `offset(n)` | `offset($n)` | Skips `n` rows. `n` is a `U64`. |

The operator tags copy the `laravel-rust` condition names: `Eq(v)`, `Ne(v)`, `Lt(v)`, `Le(v)`,
`Gt(v)`, `Ge(v)`, `In(list)`, `NotIn(list)`, `Between(low, high)`, `Like(pattern)`, `IsNull`, and
`IsNotNull`. A value is an `I64`, a `Str`, a `Bool`, a `Timestamp`, a `Nullable`, or a number
literal. A whole number literal compares as an integer.

| Verb | Result |
| --- | --- |
| `get!()` | `Try(List(Note), Laravel.Error)` |
| `first!()` | `Try(Try(Note, [NotFound]), Laravel.Error)`, the same shape as `first_where!` |
| `count!()` | `Try(U64, Laravel.Error)` |
| `exists!()` | `Try(Bool, Laravel.Error)` |

- A wrong column compiles and fails at the first run as `Framework(failure)`.
- The operator is any tag, because a closed tag union cannot type `IsNull`: its value type never
  resolves in Roc 0.1.0. A wrong tag, such as `Gte(5)`, compiles. The verb then returns
  `Framework(failure)` and sends no query.
- A filter that is not a record, such as `filter("ann")`, fails the verb in the same way.
- `count!` on a chain with a limit or an offset counts the rows that the chain returns, as
  `laravel-rust` does.
- `latest()` adds no `id` order. Rows with the same `created_at` come in the order of the database.
  A feature test calls `Test.travel!` between two creates to give the rows different times.
- A chain is data, so a pure test can read it: `Note.query().limit(15).chain.limit == Limit(15)`.
- Or-groups, `group_by`, `having`, joins, and raw expressions are not in the chain.

### Pagination

`paginate!(per_page)` ends a chain and returns one page of rows (ADR 0017):

```roc
notes = Note.query().filter({ user_id: user_id }).latest().paginate!(15)?
Ok(Inertia.render("Notes/Index", { notes: notes.map(Note.to_prop) }))
```

```roc
paginate! : Query(a), U64 => Try(Paginator(a), Laravel.Error)
map : Paginator(a), (a -> b) -> Paginator(b)
```

`paginate!` reads the page from the `page` query parameter. It runs `count!` on the chain without
its limit and offset. If the page starts before the total, it fetches the page with `limit` and
`offset`. The host then builds the other values with the `laravel-rust` `Paginator`.

`Paginator(a)` is opaque. Its only function is `map`, which changes each item and keeps the other
values. A model has no JSON encoder, so a handler maps each row to a prop record before it renders.
The paginator encodes as the flat `laravel-rust` paginator JSON:

| Key | Value |
| --- | --- |
| `current_page`, `last_page`, `per_page`, `total` | Numbers. `last_page` is at least 1. |
| `data` | The items. |
| `from`, `to` | The 1-based positions of the first and last item, or `null` on an empty page. |
| `path`, `first_page_url`, `last_page_url` | URLs from the request URL. |
| `prev_page_url`, `next_page_url` | A URL, or `null` on the first or the last page. |
| `links` | A list of `{ url, label, page, active }`: the previous page, a window of pages, and the next page. |

- A missing, zero, or non-numeric `page` gives page 1. A `per_page` of 0 becomes 1.
- A page past the last page gives an empty `data`, `null` for `from` and `to`, and no redirect.
- With more than 13 pages, `links` shows a window around the current page, plus the first two and
  the last two pages, as `laravel-rust` does. A gap entry `{ url: null, label: "...", page: null, active: false }`
  stands for the pages between. The `laravel-rust` gap entry has no `page` key.
- The page URLs drop the other query parameters of the request.
- `simple_paginate`, `cursor_paginate`, a page parameter with another name, `with_query_string`,
  `appends`, a `Note.paginate!` model verb, and accessors such as `total` are not supported.

### Update and delete

A row update and a row delete are two more forwarding entries. The record type of `Model.Update`
states the columns that an update accepts, as `Model.Create` does for a create:

```roc
update! : Model.Update(Note, { title : Str, body : Nullable(Str) })
update! = Model.update!

delete! : Model.Delete(Note)
delete! = Model.delete!

id = |note| note.id
```

`update!` reads the row id through the open record type `{ id : I64, ..others }`, so it needs no
other line. `delete!` needs the `id` line: its result holds no model type, and a type variable with a
method cannot also be a record in Roc 0.1.0. A model with no `id` method gets a "missing method"
error at its `delete!` entry.

| Verb | Laravel | Result |
| --- | --- | --- |
| `note.update!(fields)` | `$note->update($fields)` | `Try(Note, Laravel.Error)`: the row as the database holds it |
| `note.delete!()` | `$note->delete()` | `Try({}, Laravel.Error)` |
| `Note.query().filter(..).update!(fields)` | `Note::where(..)->update($fields)` | `Try(U64, Laravel.Error)`: the number of rows |
| `Note.query().filter(..).delete!()` | `Note::where(..)->delete()` | `Try(U64, Laravel.Error)`: the number of rows |

- Each update sets `updated_at` to the framework clock, unless the fields set it or the model has no
  `updated_at` field. The chain update does this as the `laravel-rust` mass update does.
- A row update of a row that is gone returns `Framework(failure)`. A row delete of a row that is
  gone returns `Ok({})`.
- A chain update or delete with an order, a limit, or an offset returns `Framework(failure)`,
  because the `laravel-rust` builder refuses it.
- The writes run no model events.

### Transactions

```roc
DB.transaction! : (() => Try(a, Laravel.Error)) => Try(a, Laravel.Error)
```

- An `Err` from the body rolls back. The body takes no transaction argument.
- Each effect inside the body joins the transaction, a listener included.
- A `DB.transaction!` inside a `DB.transaction!` returns `Framework(failure)`.

### Timestamps

- `Timestamp.now!()` returns the current time and cannot fail.
- `Timestamp` has no JSON form. Call the pure `timestamp.to_rfc3339()` in `to_props`. It gives the
  same text as the Rust app, such as `2026-12-05T02:16:02.123456Z`.

## 10. Migrations, factories, and the seeder

### Migrations

A migration is pure schema data. The host replays it, and Roc does not run during `migrate`
(ADR 0009).

```roc
migration : Migration
migration = Migration.new("0001_01_01_000000_create_users_table", [
	Schema.create("users", [
		Table.id(),
		Table.string("email").unique(),
	]),
])
```

- `Migration.new : Str, List(Schema) -> Migration`. `Schema.create : Str, List(Table) -> Schema`.
- Every item of a table list has the type `Table`. Every modifier is `Table -> Table`. The
  framework rejects a wrong modifier when `migrate` runs.
- A zero-argument item has parentheses: `Table.id()`, `Table.timestamps()`,
  `Table.remember_token()`.
- Proven items: `id`, `string`, `text`, `long_text`, `big_integer`, `timestamp`,
  `remember_token`, `timestamps`. Proven modifiers: `unique`, `nullable`, `primary`, `index`,
  `length`.
- Built items beyond the proven ones: `increments`, `big_increments`, `integer`, `small_integer`,
  `tiny_integer`, `float`, `double`, `boolean`, `char`, `medium_text`, `json`, `date`, `date_time`,
  `time`, `binary`, `uuid`, `ulid`, `foreign_id`, `soft_deletes()`. Built modifiers beyond the
  proven ones: `unsigned`, `use_current`. `length` takes a `U64`. The first spec promised every
  Laravel schema method by name, so the platform builds these common ones now.
- Foreign-key modifiers: `constrained` and `cascade_on_delete`.
  `Table.foreign_id("user_id").constrained().cascade_on_delete()` adds a foreign key from `user_id`
  to `users.id` and deletes a note when its user is deleted. `constrained` takes the table from the
  column name, as laravel-rust does: it removes `_id` and makes the plural.
- The host applies the modifiers in list order. Column modifiers such as `nullable` come before
  `constrained`. Key modifiers such as `cascade_on_delete` come after it.
  `Table.foreign_id("user_id").nullable().constrained()` makes a nullable column with a foreign key.
- Each of these orders fails the migration with a message that names the modifier: a
  `cascade_on_delete` before `constrained` or with no `constrained`, a column modifier after
  `constrained`, and `constrained` on an item that is not `foreign_id`.
- Out of scope: `references(table)`, `column`, the other on-delete and on-update actions,
  `drop_foreign`, and foreign keys with more than one column.
- The proven and built items and modifiers are the full set. Each other Laravel schema method takes
  its Laravel name in Roc casing when it is added.
- Schema operations: `Schema.create`, `Schema.table` (alter), `Schema.drop`, `Schema.drop_if_exists`.
- The platform sends the migrations to the host as part of the description JSON. An unknown item or
  modifier fails the migration with a message that names the migration and the table.
- `Cache.tables` and `Queue.tables` are the framework's own table lists, of type `List(Schema)`.
- `database/migrations/Migrations.roc` holds `all : List(Migration)`. A migration that is not in
  `all` does not run, and no check finds it.
- The host runs migrations in name order. Migrations are forward-only.
- The framework owns `migrate`, `migrate:fresh`, `migrate:status`, batches, and the test database
  refresh.
- `make:migration` writes `database/migrations/M<UTC time>_<name>.roc` and adds it to `all` in
  `Migrations.roc`. If `Migrations.roc` is missing, or `all` holds anything but `<Module>.migration`
  entries, it prints the two lines to add.
- `schema:dump` works. `schema:dump --prune` exits with an error. The framework command is private,
  so the host refuses `--prune` before the framework reads the arguments.
- Check labels are `migration 1`, `migration 2`, in list order.

### Factories

A factory lives in its model, because Roc has no circular imports (ADR 0013).

```roc
factory : () -> Factory(User, Fillable)
factory = || Factory.new(definition!, User.create!)

definition! : () => Try(Fillable, Laravel.Error)

unverified : Fillable -> Fillable
unverified = |user| { ..user, email_verified_at: Null }
```

- `User.factory().create!()` returns one model. `.count(10).create!()` returns a list.
- A state and an override are one mechanism: a pure function on the fillable record, given to
  `.state`. `.state(User.unverified)`, `.state(|user| { ..user, name: "Test User" })`.
- Fake values are hosted effects: `Fake.name!()`, `Fake.email!()`, `Fake.unique_email!()`,
  `Fake.sentence!()`, `Fake.paragraph!()`. The unique history lasts for one process.
- `Fake.sentence!()` gives 4 to 10 lorem words and a full stop. `Fake.paragraph!()` gives 3 to 6
  such sentences, one on each line. The ranges are those of the framework `Faker`.
- `Hash.make!` in a definition runs bcrypt for each row, about 170 ms outside a test.

### The seeder

The app has one seeder, `DatabaseSeeder.run! : {} => Try({}, Laravel.Error)`, in the `seeder`
field.

- `db:seed`, `migrate --seed`, and `migrate:fresh --seed` run it.
- Each write joins the seeding transaction. An `Err` from `run!` rolls back every row, and the
  command exits with 1.
- A second seeder is a plain Roc function that `run!` calls. `db:seed <name>` does not exist.

## 11. Commands, schedule, auth, events, log, and channels

### Commands

```roc
command : Command
command = Command.new("inspire", handle!).description("Display an inspiring quote")

handle! : Command.Input => Try({}, Laravel.Error)
```

- A command is in `console/`, listed in the `commands` field.
- `Ok({})` exits with code 0. An `Err` prints one line in the Console error style and exits with
  code 1. `Err(Abort(n))` prints `the command stopped with Abort(n)`. An abort status is not an exit
  code. `Err(Framework(failure))` prints the framework message.
- `Command.Input :: [Input]` is opaque and has no accessor yet. The command takes no argument, so an
  extra argument exits with code 2.
- Output: `Console.line!`, `Console.info!`, `Console.warn!`, `Console.error!`. Each takes a `Str`
  and returns `{}`. A call outside a command is a `crash`.
- `Inspiring.quote!() : Try(Str, Laravel.Error)`.
- `./app inspire`, `list`, and `help` work by the framework's own rules.

### Schedule

```roc
schedule: [Schedule.command("inspire").hourly()]
```

- Each frequency method of `laravel-rust` with plain arguments is a chain method with the same
  name: `.hourly()`, `.daily()`, `.daily_at("13:00")`, `.cron("* * * * *")`.
- The built methods are the zero-argument frequencies, `hourly_at`, `daily_at`, `at`, `twice_daily`,
  `twice_daily_at`, `monthly_on`, and `cron`. A method with a `Weekday` or a list argument, such as
  `weekly_on` or `days`, is not built.
- `schedule:run` starts the same executable for each due command.

### Auth

The session guard declaration:

```roc
# models/User.roc
auth : Auth.Provider(User)
auth = Auth.provider()

# main.roc
auth: Auth.session(User.auth),
```

- The guard reads the columns `id`, `email`, `password`, and `remember_token` by convention. The
  login field is `email`.
- A model without one of these columns stops the app at start.
- The guard loads every column of the provider's model and keeps the whole row (ADR 0019).

The guard effects (ADR 0019):

```roc
Auth.attempt! : { email : Str, password : Str } => Try({}, Laravel.Error)
Auth.login! : { id : I64, ..others } => Try({}, Laravel.Error)
Auth.logout! : () => Try({}, Laravel.Error)
Auth.id! : () => Try(I64, Laravel.Error)
Auth.user! : () => Try(Try(a, [Guest]), Laravel.Error)
	where [a.parser_for : Row.Format -> Row.Parser(a), a.table : () -> Str]
Redirect.intended : Str, params -> Redirect where [params.Json.Encodable([])]
```

- `Auth.attempt!` checks the password and logs the user in. A mismatch is the `laravel-rust`
  `InvalidInput` with "These credentials do not match our records." on `email`, as
  `Framework(failure)`. A browser goes back with the error and the old input. A JSON client gets
  422.
- `Auth.login!` loads the user row by `id` and logs it in, as Laravel `Auth::login($user)`. An `id`
  with no row is `Framework(failure)`. A login gives the session a new ID.
- `Auth.logout!` logs the user out. It clears the session data and gives the session a new ID.
- `Auth.id!` for a guest is the `laravel-rust` unauthenticated error, as `Framework(failure)`. A
  browser goes to the route named `login`. A JSON client gets 401, as with `Authenticate`.
- `Auth.user!` returns `Ok(Err(Guest))` for a guest. For a user, it decodes the kept row with the
  annotated model, with no second query. A model whose `table()` is not the guard table is
  `Framework(failure)`.
- A `Test.Call.acting_as` user is the logged-in user for `Auth.id!` and `Auth.user!`.
- Each effect runs in a route handler, an app middleware, or the Inertia `share!`. The share reads
  the logged-in user with `Auth.user!`, as Breeze does. In a command, a seeder, or a test body, each
  effect is `Framework(failure)`.
- `Redirect.intended(name, params)` is pure. When the host builds the response, it pulls the
  session key `url.intended`, which `Authenticate` sets. If the key is missing, the host uses the
  URL of the named route. `params` are as `Redirect.route` takes them.
- `Auth.check!`, `Hash.check!`, `Session.regenerate!`, `invalidate!`, remember me, and a login
  throttle do not exist yet.

The token guard declaration (ADR 0026):

```roc
# models/ApiToken.roc
user! : Auth.TokenUser   # Request => Try(Try(I64, [Guest]), Laravel.Error)

# main.roc
auth: Auth.session(User.auth).token(ApiToken.user!),
```

- The route middleware `AuthenticateToken` runs the token guard through `roc_guard`. The host
  loads the user row by the id, so `Auth.id!`, `Auth.user!`, and `Auth.authorize!` read that user.
  An id with no row is a guest.
- A guest gets the response of `Authenticate`. Every request to an `api` route expects JSON in
  `laravel-rust`, so a guest there gets 401.
- The token guard runs with no request parts, so an auth effect inside it is `Framework(failure)`.
- `Request.bearer_token` reads `Authorization: Bearer <token>`, with the scheme in any case.
  `Test.Call.with_token` sends that header.

```roc
store! : Request => Try(Redirect, Laravel.Error)
store! = |request| {
	credentials : { email : Str, password : Str }
	credentials = request.validate_with!({ email: [Required, String, Email], password: [Required, String] })?
	Auth.attempt!(credentials)?
	Ok(Redirect.intended("dashboard", {}))
}
```

Policies (ADR 0021). A policy is a module of pure abilities, such as `policies/NotePolicy.roc`.
An ability takes the user and one model, and returns `Auth.Access`:

```roc
Auth.Access : [Allow, Deny]
Auth.authorize! : (u, m -> Auth.Access), m => Try({}, Laravel.Error)
	where [u.parser_for : Row.Format -> Row.Parser(u), u.table : () -> Str]
```

- The bootstrap file registers no policy. A handler passes the ability function.
- `Auth.authorize!` decodes the logged-in user from the guard row, as `Auth.user!` does, and runs
  the ability with the user and the model. `Allow` returns `Ok({})`.
- `Deny` is the `laravel-rust` `Access::deny("This action is unauthorized.").authorize()`, as
  `Framework(failure)`. The framework renders a 403: the Inertia error page with `error.message`, a
  JSON `{"message": "This action is unauthorized."}`, or the HTML error page.
- A guest gets the same 403 before the guard table check, and the ability does not run.
- A user model whose `table()` is not the guard table is `Framework(failure)`, as with `Auth.user!`.
- Outside a request, `Auth.authorize!` is `Framework(failure)`.
- `authorize!` does not find the record. A missing record is a 404 from the lookup first.
- `DenyWith(Str)`, `DenyAsNotFound`, `Auth.can!`, the `before` hook, abilities with no model or
  more arguments, a nullable user, and gates do not exist yet.

```roc
# policies/NotePolicy.roc
update : User, Note -> Auth.Access
update = |user, note| if note.user_id == user.id Allow else Deny

# http/handlers/Notes.roc
update! : Request => Try(Redirect, Laravel.Error)
update! = |request| {
	note : Note
	note = request.model!("note")?
	Auth.authorize!(NotePolicy.update, note)?
	...
}
```

### Events and listeners

An event is a nominal record that states its name (ADR 0014):

```roc
ExampleEvent := { id : U64 }.{
	name = || "example-event"
	encoder_for : _
	parser_for : _
}
```

- A listener is `handle! : ExampleEvent => Try({}, Laravel.Error)` in `listeners/`.
- The bootstrap file lists each listener: `events: [Event.listen(Example.handle!)]`.
  `Event.listen` reads the event name from the argument type.
- `Event.dispatch!(ExampleEvent.{ id: 1 }) : Try({}, Laravel.Error)` runs each listener inline,
  in list order, before it returns.
- An `Err` from a listener stops the later listeners and is the result. The tag is kept, so
  `Abort(422)` stays `Abort(422)`.
- A listener inside `DB.transaction!` joins that transaction.
- A dispatch with no listener does nothing. Several listeners for one event are legal.
- Use one name for each event type. Two types with one name make the dispatch return
  `Framework(failure)`.

### Log

`Log.debug!`, `Log.info!`, `Log.warn!`, `Log.error!` each take a message and a plain record of
fields, and return `{}`.

```roc
Log.info!("Example event received", { id: event.id })
```

The fields reach `tracing` as JSON text in one field named `fields`, not as separate fields. With
`LOG_FORMAT=json` the line has `"fields":{"fields":"{\"id\":1}"}`. The level, the message, and the
request fields are correct. An unsuffixed number literal in the fields is a `Dec` and writes `7.0`.
`Log` writes nothing in a feature test.

### Broadcast channels

```roc
Channel.private("example-channel", |_request| Ok(Bool.True))
```

- The authorize function is `Request => Try(Bool, Laravel.Error)`. `Ok(Bool.False)` is 403. An
  `Err` maps as in a handler.
- `routes/Channels.roc` holds the list, in the field `routing.channels`.
- Authorization needs a Reverb connection. With `BROADCAST_CONNECTION=log`, every subscription is
  403.

## 12. Testing

Two kinds of test, run by two commands (ADR 0015).

**A pure test** is a top-level `expect` in any app module. `roc test main.roc` runs it with no
host. Use it for a config section with `Config.Env.from_pairs`, for `to_props`, and for any pure
function.

**A feature test** sends a request through the host.

```roc
the_api_reports_laravels_version : Test
the_api_reports_laravels_version = Test.new("the api reports laravels version", |{}| {
	_ = Test.get!("/api/version")
		.assert_ok!()
		.assert_json!({ laravel: Laravel.version!() })
	Ok({})
})
```

- One file per resource in `tests/`. `tests/Tests.roc` holds `all`. The bootstrap file has
  `tests: Tests.all`.
- `roc main.roc test` runs the feature tests. It starts only when `APP_ENV` is `testing`. Keep a
  `.env.testing` with `APP_ENV=testing`.
- The test API is larger than `example-app` needs. The failure handle, the Inertia and session, and
  the routes work need `Test.request`, `assert_status!`, `assert_see!`, `assert_header!`, and
  `assert_redirect_to!` to prove their criteria, and the Part 2 tests use `assert_status!` and
  `Test.request`.
- `Test.get!(path)` returns a test response.
- `Test.request(path)` returns a `Test.Call` for a GET. `Test.post(path)`, `Test.put(path)`, and
  `Test.delete(path)` return a `Test.Call` with that method. There is no `patch`; use
  `.method("PATCH")`. `.send!()` sends the request. The chain methods are:
  - `.method(text)` and `.header(name, value)`.
  - `.body(text)` sends the text as it is. Send a `content-type` header with it.
  - `.form(record)` sends the record as `application/x-www-form-urlencoded`. Each field must be
    text, a number, or a `Bool`. A nested record or a list fails the test, and the host does not
    send the request.
  - `.json(record)` sends the record as JSON and sets `Accept: application/json`.
  - The last `body`, `form`, or `json` call sets the body. A call with none sends no body.
  - `.from(page)` sets the `Referer` header to the page, so a redirect back returns to it.
  - `.follow_redirects()` follows each redirect within the app and returns the last response. A
    `301`, `302`, or `303` becomes a GET with no body. The cookies carry over. Ten redirects fail
    the test.
  - `.with_cookies_from(response)` continues the session of an earlier response.
  - `.acting_as(user)` takes any record with `id : I64` and sends only the id. The host loads the
    guard row with that id through the provider of the session guard. The session holds no login.
    An id with no row fails the test with a message that names the id, and the host does not send
    the request.
- An assertion on a request that the host did not send adds no second failure.
- The framework test client sends `sec-fetch-site: same-origin`, so a `POST` passes the forgery
  check. Send `sec-fetch-site: cross-site` to test the check.
- `Test.new(name, body).with_env(name, value)` sets an environment variable for the application of
  that test.
- Assertions: `assert_ok!()`, `assert_status!(code)`, `assert_json!(record)`, `assert_see!(text)`,
  `assert_dont_see!(text)`, `assert_header!(name, value)`, `assert_redirect_to!(path)`, and
  `assert_inertia!(|page| page.component("Welcome"))`. An assertion records a failure and returns
  the response, so the chain continues.
- `assert_inertia!` takes a pure chain of page checks. The host runs each check on the
  `laravel-rust` `AssertablePage`, and each failed check records its own failure. With no check,
  the response must hold an Inertia page. The page checks are:
  - `.component(name)`: the page component is `name`.
  - `.has_count(path, count)`: the prop at `path` is a list or a record with `count` items.
  - `.equals(path, value)`: the prop at `path` equals `value`. Records match in any field order.
  - `.flash(path, value)`: the page `flash` field at `path` equals `value` (ADR 0022). It does not
    read the props.
  - A path is dotted, and a number selects a list item, such as `notes.data.0.id`. A `value`
    satisfies `Json.Encodable([])`. The names come from `laravel-rust`, because `where` is a
    reserved word in Roc.
  - A missing prop fails `has_count` and `equals`. There is no check for a missing prop or a missing
    page flash key.

```roc
_ = Test.post("/notes").form({ title: "Groceries" }).follow_redirects().send!()
	.assert_inertia!(|page| page.component("Notes/Show")
		.equals("note.title", "Groceries")
		.flash("toast", { type: "success", message: "Note created." }))
```
- Session and validation assertions read the session that the request left.
  - `assert_invalid!(fields)` fails when a field has no validation error. It reads the session
    `errors`, or the JSON `errors` of a 422. An empty list fails when no field has an error.
  - `assert_session_has_input!(key, value)` fails when the old input at the dot-notation key is not
    `value`. `value` is any `Json.Encodable` value, such as `"Milk"`.
  - `assert_session_missing_input!(key)` fails when the request flashed old input at the
    dot-notation key, as for a `password` field.
  - `assert_authenticated!()` fails when the session holds no logged-in user. It reads
    `_auth.web.id`, so a request sent `acting_as` a user fails it.
  - `assert_guest!()` fails when the session holds a logged-in user.
  - Each one fails on a route with no session.
- Database assertions check a table of the test database. Each one records a failure and returns
  `{}`.
  - `Test.assert_database_has!(table, columns)` fails when no row has the column values.
  - `Test.assert_database_missing!(table, columns)` fails when a row has the column values.
  - `Test.assert_database_count!(table, count)` fails when the table has another number of rows.
  - `columns` is any `Json.Encodable` record, such as `{ email: user.email }`. An annotated
    `Nullable` `Null` matches SQL NULL. A number matches the same number, so `1` matches `1.0`.
- `Test.travel!(Seconds(n))` moves the clock of the application forward and stops it there until the
  test ends. The amount is `Seconds`, `Minutes`, `Hours`, or `Days`. `Timestamp.now!` and the
  timestamps of a create read this clock. Travel twice to make two rows exactly `n` seconds apart:
  the first travel stops the clock.
- A test continues after a failed assertion. An `Err` from the body fails the test. A server error
  that no assertion read fails the test.
- Each feature test gets a new application and a migrated test database. The host discards the
  changes.
- The tests run one at a time, in list order. Each takes 1 ms to 7 ms.
- The test name is the report text and the seed of the fake values.
- A test must not send a request from inside `DB.transaction!`. The request waits and fails.
- The report has one `PASS` or `FAIL` line per test, each failure message, and a total. The exit
  code is 1 if a test failed.
- A test fails when the host still keeps a failure handle after the test.
- `.env.testing` selects the test database. With `DB_CONNECTION=postgres` in the process
  environment, the tests run on Postgres. The framework makes numbered copies of the database for
  the tests, such as `laravel_1` for the database `laravel`.

## 13. Roc 0.1.0 traps for an app author

| Trap | What to write |
| --- | --- |
| `{ email }` is a block, not a record. | `{ email: email }` |
| `?` on the last expression of a function is a type error. | Bind the value, then return `Ok(value)`. |
| An unsuffixed number literal is a `Dec`. | `1.U64`, `0.I64` |
| `roc build` writes an executable for a broken app. | Run `roc check main.roc` first. |
| `roc check` gives wrong errors after a check of one platform module. | `roc check --no-cache main.roc` |
| `roc check` of the app can crash with a segmentation fault when a platform module has a type error. | Check the platform module alone. |
| `==` on a nominal type does not compile. | Add `is_eq : _` to the type. |
| `==` on `Try(_, Laravel.Error)` does not compile. | Match on the result. |
| A bare `Nullable.Null` has no type. | Annotate the value. |
| A list cannot hold a zero-argument and a one-argument function. | Each handler takes the request. |
| A constant whose type has a type variable is rejected. | Write a zero-argument function, such as `Auth.provider()`. |
| `expect` inside an effectful body is dropped by a `speed` build. | Use a feature test assertion. |

---

# Part 2: `example-app` in Roc

## 14. File map

`examples/example-app/` in the platform repository holds every file of Part 2. Section 15 gives
each file as it is there. `roc check main.roc`, `roc test main.roc`, and `roc main.roc test` pass, on
sqlite and on Postgres.

| Rust file | Roc file |
| --- | --- |
| `src/main.rs`, `src/lib.rs`, `src/app.rs` | `main.roc` |
| `src/routes/web.rs`, `api.rs`, `channels.rs` | `routes/Web.roc`, `Api.roc`, `Channels.roc` |
| `src/http/handlers/welcome.rs` | `http/handlers/Welcome.roc` |
| `src/http/middleware/handle_inertia_requests.rs` | `http/middleware/HandleInertiaRequests.roc` |
| `src/http/middleware/mod.rs` (`example_middleware`) | `http/middleware/ExampleMiddleware.roc` |
| `src/config/cors.rs`, `database.rs`, `services.rs` | `config/Cors.roc`, `Database.roc`, `Services.roc` |
| `src/console/inspire.rs`, `console/mod.rs` (schedule) | `console/Inspire.roc`, the `schedule` field |
| `src/models/user.rs` | `models/User.roc` |
| `src/events/mod.rs` | `events/ExampleEvent.roc` |
| `src/listeners/mod.rs` | `listeners/Example.roc` |
| `database/migrations/*.rs` | `database/migrations/M*.roc`, `Migrations.roc` |
| `database/seeders/mod.rs` | `database/seeders/DatabaseSeeder.roc` |
| `tests/api.rs`, `tests/welcome.rs` | `tests/Api.roc`, `tests/Welcome.roc`, `tests/Tests.roc` |
| `src/testing.rs` | `.env.testing`. The host calls `for_testing`. |
| `build.rs`, `Cargo.toml`, `Cargo.lock`, `rustfmt.toml`, `.cargo/` | removed |
| `resources/`, `public/`, `storage/`, `package.json`, `vite.config.ts`, `tsconfig.json` | unchanged |

## 15. The files

### `main.roc`

```roc
app [application] { pf: platform "../../platform/main.roc" }

import pf.Application
import pf.Auth
import pf.Event
import pf.Middleware
import pf.Schedule
import config/Cors
import config/Database
import config/Services
import console/Inspire
import database/migrations/Migrations
import database/seeders/DatabaseSeeder
import listeners/Example
import models/User
import routes/Web
import routes/Api
import routes/Channels
import http/middleware/HandleInertiaRequests
import http/middleware/ExampleMiddleware
import tests/Tests

application : Application
application = Application.{
	routing: Application.Routing.{
		web: Web.routes,
		api: Api.routes,
		channels: Channels.routes,
		health: "/up",
	},
	middleware: Application.Groups.{
		web: [
			Middleware.append(HandleInertiaRequests.middleware),
			Middleware.append(ExampleMiddleware.middleware),
		],
	},
	config: Application.Sections.{
		cors: Cors.cors,
		database: Database.database,
	},
	auth: Auth.session(User.auth),
	migrations: Migrations.all,
	seeder: DatabaseSeeder.run!,
	commands: [Inspire.command],
	schedule: [Schedule.command("inspire").hourly()],
	events: [Event.listen(Example.handle!)],
	tests: Tests.all,
}
```

- The header names the platform at `../../platform/main.roc`, because the app is in
  `examples/example-app/` of the platform repository. An app next to the platform repository
  names `../roc-laravel/platform/main.roc`.
- `main.roc` imports `config/Services`, but no field uses it. Without the import, Roc does not
  compile the module, and `roc test main.roc` does not run its `expect` lines.

### `routes/Web.roc`

```roc
import pf.Laravel
import pf.Route
import ../http/handlers/Welcome as Welcome

Web := [].{
	routes : List(Route)
	routes = [
		Route.get("/", Welcome.show!),
		Route.fallback(|_request| Laravel.abort(404)).without_middleware(PreventRequestForgery),
	]
}
```

### `routes/Api.roc`

```roc
import pf.Laravel
import pf.Response
import pf.Route

Api := [].{
	routes : List(Route)
	routes = [
		Route.get("/version", |_request| Ok(Response.json({ laravel: Laravel.version!() }))),
		Route.fallback(|_request| Laravel.abort(404)),
	]
}
```

### `routes/Channels.roc`

```roc
import pf.Channel

Channels := [].{
	routes : List(Channel)
	routes = [
		Channel.private("example-channel", |_request| Ok(Bool.True)),
	]
}
```

### `http/handlers/Welcome.roc`

```roc
import pf.Inertia
import pf.Laravel
import pf.Request

Welcome := [].{
	show! : Request => Try(Inertia.Page, Laravel.Error)
	show! = |_request| Ok(Inertia.render("Welcome", { laravelVersion: Laravel.version!() }))
}
```

### `http/middleware/HandleInertiaRequests.roc`

```roc
import pf.Config
import pf.Inertia
import pf.Laravel
import pf.Middleware
import pf.Nullable
import pf.Request
import pf.Session

HandleInertiaRequests := [].{
	middleware : Middleware
	middleware = Inertia.middleware({ share!, error_page: "Error" })

	share! : Request => Try({ name : Str, status : Nullable(Str) }, Laravel.Error)
	share! = |_request| {
		status : Try(Str, [NotFound])
		status = Session.get!("status")
		Ok({ name: Config.app!().name, status: Nullable.from_try(status) })
	}
}
```

### `http/middleware/ExampleMiddleware.roc`

```roc
import pf.Laravel
import pf.Middleware
import pf.Next
import pf.Request
import pf.Response

ExampleMiddleware := [].{
	middleware : Middleware
	middleware = Middleware.new(handle!)

	handle! : Request, Next => Try(Response, Laravel.Error)
	handle! = |request, next| Ok(next.run!(request))
}
```

### `config/Cors.roc`

```roc
import pf.Config

Cors := [].{
	cors : Config.Env -> Config.Cors
	cors = |_env| Config.Cors.{
		paths: ["api/*"],
		methods: Any,
		origins: Any,
		origin_patterns: [],
		headers: Any,
		exposed_headers: [],
		max_age: Seconds(0),
		credentials: Bool.False,
	}
}

expect {
	cors = Cors.cors(Config.Env.from_pairs([]))
	cors.paths == ["api/*"] and cors.max_age == Seconds(0) and cors.origins == Any and !cors.credentials
}
```

### `config/Database.roc`

```roc
import pf.Config

Database := [].{
	database : Config.Env -> Config.Database
	database = |env|
		Config.Database.from_env(env)
			.add_connection("postgres", Config.Connection.new("postgres://postgres@127.0.0.1/laravel"))
			.apply_env(env)
}
```

### `config/Services.roc`

`example-app` declares this section and never reads it. A handler reads it with
`Config.get!(Services.sentry)`. The `expect` lines are pure tests of the section (section 12).

```roc
import pf.Config
import pf.Nullable

Services := [].{
	sentry : Config.Env -> { dsn : Nullable(Str) }
	sentry = |env| { dsn: Nullable.from_try(env.get("SENTRY_DSN")) }
}

dsn_of : List((Str, Str)) -> Str
dsn_of = |pairs| match Services.sentry(Config.Env.from_pairs(pairs)).dsn {
	Value(text) => text
	Null => "null"
}

expect dsn_of([("SENTRY_DSN", "https://key@sentry.example/1")]) == "https://key@sentry.example/1"
expect dsn_of([("SENTRY_DSN", "")]) == "null"
expect dsn_of([]) == "null"
```

### `console/Inspire.roc`

```roc
import pf.Command
import pf.Console
import pf.Inspiring
import pf.Laravel

Inspire := [].{
	command : Command
	command = Command.new("inspire", handle!).description("Display an inspiring quote")

	handle! : Command.Input => Try({}, Laravel.Error)
	handle! = |_input| {
		quote = Inspiring.quote!()?
		Console.line!(quote)
		Ok({})
	}
}
```

### `models/User.roc`

```roc
import pf.Auth
import pf.Factory
import pf.Fake
import pf.Hash
import pf.Laravel
import pf.Model
import pf.Nullable
import pf.PasswordHash
import pf.RememberToken
import pf.Timestamp

User := {
	id : I64,
	name : Str,
	email : Str,
	email_verified_at : Nullable(Timestamp),
	password : PasswordHash,
	remember_token : Nullable(RememberToken),
	created_at : Timestamp,
	updated_at : Timestamp,
}.{
	parser_for : _
	table = || "users"

	auth : Auth.Provider(User)
	auth = Auth.provider()

	Fillable : {
		name : Str,
		email : Str,
		email_verified_at : Nullable(Timestamp),
		password : PasswordHash,
	}

	create! : Model.Create(User, Fillable)
	create! = Model.create!

	factory : () -> Factory(User, Fillable)
	factory = || Factory.new(definition!, User.create!)

	definition! : () => Try(Fillable, Laravel.Error)
	definition! = || Ok({
		name: Fake.name!(),
		email: Fake.unique_email!(),
		email_verified_at: Value(Timestamp.now!()),
		password: Hash.make!("password")?,
	})

	unverified : Fillable -> Fillable
	unverified = |user| { ..user, email_verified_at: Null }
}
```

`example-app` reads no user, so the model has no read verb and no `to_props`. Section 9 shows how
to add each.

### `events/ExampleEvent.roc`

```roc
ExampleEvent := { id : U64 }.{
	name = || "example-event"
	encoder_for : _
	parser_for : _
}
```

### `listeners/Example.roc`

```roc
import pf.Laravel
import pf.Log
import ../events/ExampleEvent as ExampleEvent

Example := [].{
	handle! : ExampleEvent => Try({}, Laravel.Error)
	handle! = |event| {
		Log.info!("Example event received", { id: event.id })
		Ok({})
	}
}
```

### `database/migrations/M0001_01_01_000000_create_users_table.roc`

```roc
import pf.Migration
import pf.Schema
import pf.Table

M0001_01_01_000000_create_users_table := [].{
	migration : Migration
	migration = Migration.new("0001_01_01_000000_create_users_table", [
		Schema.create("users", [
			Table.id(),
			Table.string("name"),
			Table.string("email").unique(),
			Table.timestamp("email_verified_at").nullable(),
			Table.string("password"),
			Table.remember_token(),
			Table.timestamps(),
		]),
		Schema.create("sessions", [
			Table.string("id").primary(),
			Table.big_integer("user_id").nullable().index(),
			Table.string("ip_address").length(45).nullable(),
			Table.text("user_agent").nullable(),
			Table.long_text("payload"),
			Table.timestamp("last_activity").index(),
		]),
	])
}
```

### `database/migrations/M0001_01_01_000001_create_cache_table.roc`

```roc
import pf.Cache
import pf.Migration

M0001_01_01_000001_create_cache_table := [].{
	migration : Migration
	migration = Migration.new("0001_01_01_000001_create_cache_table", Cache.tables)
}
```

### `database/migrations/M0001_01_01_000002_create_jobs_table.roc`

```roc
import pf.Migration
import pf.Queue

M0001_01_01_000002_create_jobs_table := [].{
	migration : Migration
	migration = Migration.new("0001_01_01_000002_create_jobs_table", Queue.tables)
}
```

### `database/migrations/Migrations.roc`

```roc
import pf.Migration
import M0001_01_01_000000_create_users_table
import M0001_01_01_000001_create_cache_table
import M0001_01_01_000002_create_jobs_table

Migrations := [].{
	all : List(Migration)
	all = [
		M0001_01_01_000000_create_users_table.migration,
		M0001_01_01_000001_create_cache_table.migration,
		M0001_01_01_000002_create_jobs_table.migration,
	]
}
```

### `database/seeders/DatabaseSeeder.roc`

```roc
import pf.Laravel
import ../../models/User as User

DatabaseSeeder := [].{
	run! : {} => Try({}, Laravel.Error)
	run! = |{}| {
		_user = User.factory()
			.state(|user| { ..user, name: "Test User", email: "test@example.com" })
			.create!()?
		Ok({})
	}
}
```

### `tests/Api.roc`

```roc
import pf.Laravel
import pf.Test

Api := [].{
	the_api_reports_laravels_version : Test
	the_api_reports_laravels_version = Test.new(
		"the api reports laravels version",
		|{}| {
			_ = Test.get!("/api/version")
				.assert_ok!()
				.assert_json!({ laravel: Laravel.version!() })
			Ok({})
		},
	)

	the_health_route_answers : Test
	the_health_route_answers = Test.new(
		"the health route answers",
		|{}| {
			_ = Test.get!("/up").assert_ok!()
			Ok({})
		},
	)
}
```

### `tests/Welcome.roc`

```roc
import pf.Nullable
import pf.Test

Welcome := [].{
	the_welcome_page_renders : Test
	the_welcome_page_renders = Test.new(
		"the welcome page renders",
		|{}| {
			_ = Test.get!("/").assert_ok!()
			Ok({})
		},
	)

	every_page_shares_the_app_name_and_status : Test
	every_page_shares_the_app_name_and_status = Test.new(
		"every page shares the app name and status",
		|{}| {
			status : Nullable(Str)
			status = Null
			_ = Test.request("/").header("X-Inertia", "true").send!()
				.assert_ok!()
				.assert_json!({ component: "Welcome", props: { name: "Laravel", status } })
			Ok({})
		},
	)

	an_unknown_page_renders_the_error_page : Test
	an_unknown_page_renders_the_error_page = Test.new(
		"an unknown page renders the error page",
		|{}| {
			_ = Test.request("/nope").header("X-Inertia", "true").send!()
				.assert_status!(404)
				.assert_json!({ component: "Error", props: { name: "Laravel", error: { status: 404.U16 } } })
			Ok({})
		},
	)
}
```

### `tests/Tests.roc`

```roc
import pf.Test
import Api
import Welcome

Tests := [].{
	all : List(Test)
	all = [
		Api.the_api_reports_laravels_version,
		Api.the_health_route_answers,
		Welcome.the_welcome_page_renders,
		Welcome.every_page_shares_the_app_name_and_status,
		Welcome.an_unknown_page_renders_the_error_page,
	]
}
```

The Rust `example-app` has two feature tests. The Roc app adds three: the health check, the shared
props, and the error page. These parts have no Rust code in the app, so a test of the app is their
only proof.

### `.env.testing`

The host calls `for_testing`, which reads this file and sets the framework fallbacks. The values
below are the overrides of `src/testing.rs`.

```
APP_ENV=testing
APP_DEBUG=true
BCRYPT_ROUNDS=4
BROADCAST_CONNECTION=discard
CACHE_STORE=memory
FEATURE_STORE=memory
INERTIA_SSR=false
MAIL_MAILER=log
OTEL_SDK_DISABLED=true
QUEUE_CONNECTION=sync
SEARCH_ENGINE=database
SESSION_DRIVER=memory
SMS_SENDER=log
WORKFLOW_STORE=memory
DB_CONNECTION=sqlite
DATABASE_URL=sqlite://storage/app/database.sqlite?mode=rwc
```

The last two lines are not in `src/testing.rs`. The framework default connection is `postgres`,
and a clean checkout has no Postgres server. So a clean checkout with no `.env` runs its feature
tests on sqlite. To run them on Postgres, set `DB_CONNECTION=postgres` and `DATABASE_URL` in the
process environment. The process environment wins over `.env.testing`.

## 16. Differences a user of `example-app` can see

`tests/inertia/parity.sh` and `tests/postgres/parity.sh` compare the Roc app with the Rust
`example-app` binary. On Postgres, with the `.env` of the Rust app, these are the same:
`migrate:fresh --seed` output, the schema, the seeded user, `GET /`, `GET /nope`,
`GET /api/version`, `GET /api/nope`, `GET /up`, the cookie names, the database sessions, and the
form of the `inspire` output. The version numbers differ, as the table shows. The Rust binary for
Postgres is a copy of the app with the `database-postgres` feature, because the app itself builds
only the sqlite driver.

| Area | Rust `example-app` | Roc `example-app` |
| --- | --- | --- |
| `route:list` | columns `Method`, `URI`, `Handler`; a handler path | a table with `Method`, `URI`, `Name`; the route name, or `Closure` |
| `Log` fields | each field as a JSON field, such as `"id":1` | one field `fields` that holds JSON text |
| Seeder events | `without_events` | a write fires no model event in any case |
| Laravel version | `example-app` pins 0.1.5 | the platform pins `=0.1.6` |
| Throughput, `GET /` with a cookie session | 39,417 requests/s | 33,229 requests/s, measured on the prototype host |
| `make:migration` | writes a `.rs` file | writes a `.roc` file and adds it to `all` |
| `schema:dump --prune` | deletes `.rs` files | exits with an error |
| Database drivers | sqlite | sqlite and Postgres |

---

# Part 3: the platform developer

## 17. The platform repository

```
build.sh                 the one platform entry point
test.sh                  runs every test suite: both example apps and the check cases
make-sysroot.sh          the record of how the sysroot stubs were made
glue/                    the glue spec of the Roc source at commit 2dd7d7498c (committed)
platform/
  main.roc               the platform header, the dispatch functions, the Application check
  *.roc                  one flat module per subsystem and type
  Host<Subsystem>.roc    the hosted effects of one subsystem; not exposed to an app
  Check.roc              the Application check; each subsystem module has its `problems` rules
  Describe.roc           the description of the Application, as JSON text
  Reply.roc              the reply of a dispatch function
  targets/
    macos-sysroot/       .tbd stubs for CoreFoundation and Security, from MacOSX26.5.sdk (committed)
    arm64mac/libhost.a   the built host (not committed, about 75 MB)
host/
  Cargo.toml             laravel-rust = "=0.1.6" with sqlite and Postgres, panic = "unwind"
  Cargo.lock             committed
  src/roc_platform_abi.rs  the roc glue output (committed)
  src/bridge/            the only module that touches Roc; one file per subsystem
examples/example-app/    Part 2
examples/proofs/         feature tests of spec behaviour that `example-app` does not use
examples/notes-app/      the notes app: auth, notes CRUD, and ownership (the "real CRUD app" milestone)
tests/check/<case>/      an app that breaks rules, and the `roc check` message it must give
tests/compile/           apps with a type error, and a line that the `roc check` output must contain
tests/cors/  tests/inertia/  tests/postgres/   comparisons with the Rust example-app binary
tests/migrate/  tests/routes/  tests/serve/    expected output and serve checks that test.sh runs
```

`./build.sh` runs three steps. It links no app.

1. Run `roc glue` with the spec in `glue/` to write `host/src/roc_platform_abi.rs`.
2. Run `cargo build --release --lib --locked` in `host/`.
3. Copy `libhost.a` to `platform/targets/arm64mac/`.

Rules:

- No `build.rs` runs `roc glue`, so cargo does not depend on the `roc` binary.
- Use the glue spec `src/glue/src/RustGlue.roc` of the Roc source at commit `2dd7d7498c`. A newer
  spec does not compile on Roc 0.1.0.
- Roc 0.1.0 cannot read the `MacOSX27.2.sdk` stubs. So the platform ships its own sysroot.
- A module in the `exposes` list of `platform/main.roc` must also be imported there.
- The glue names a type of a hosted effect from the module and the function: `HostDb.first!` gives
  `HostDbFirstResult`. So a hosted function does not repeat its module name.

## 18. Boot and dispatch

1. The host calls `roc_describe` one time. It returns a description of the Application as JSON
   text, which the host reads with `serde`. So a new field needs no new glue. The description has each
   route's method, URI, name, and excluded built-in middleware; the health path; each command,
   migration, listener, channel, and test; the guard table and columns; the schedule; and the
   middleware of each group. It cannot have the config steps, because it is a constant with no
   Env. The `with_config` callback calls `roc_config`, which returns the steps as JSON text.
2. The host fills its static tables from the description.
3. The host builds the Laravel application with `Application::configure()` and calls
   `Application::run()`, which owns argv and the tokio runtime.
4. The host enters Roc through one dispatch function per kind, by group and index. It stores no
   Roc function.

| Dispatch function | Called for |
| --- | --- |
| `roc_handle(group, index, request)` | a route handler, in the group `Web` or `Api` |
| `roc_middleware(group, index, request)` | an app middleware, in the group `Global`, `Web`, or `Api` |
| `roc_share(group, index, request)` | `share!` of the Inertia middleware, with the same groups |
| `roc_command(index)` | an app command |
| `roc_seed` | the seeder |
| `roc_listen(index, payload)` | a listener, with the event as JSON |
| `roc_authorize(index, request)` | a channel authorize function |
| `roc_guard(request)` | the token guard |
| `roc_run_test(index)` | a feature test |
| `roc_config()` | the framework section functions. The Env comes from the effect `HostConfig.env!`. |

The group is the tag union `Group` of `platform/Group.roc`, one enum on both sides. Each dispatch
function except `roc_config` returns the tag union `Reply` of `platform/Reply.roc`: `Done`, `Json`,
`Inertia`, `Text`, `RedirectPath`, `RedirectRoute`, `Downstream` (the response of `next.run!`),
`Shared` (shared props), `Decision` (a channel accepts or refuses), `UserId` and `Guest` (the token
guard finds a user or none), `Abort`, and `Failure`. Each
payload has named fields, and the response tags carry headers as JSON text. The bridge decodes it
once into the Rust enum `bridge::Reply`. The assertion of `HostTest.assert!` and the change of
`HostSession.write!` are tag unions too.

## 19. The bridge rule

Roc has no async construct. A hosted effect is a synchronous call. The Laravel context is a tokio
task-local, so a blocking thread does not have it (ADR 0005).

1. Before each call of a dispatch function, the host captures `Context::current()`, the runtime handle, and a
   clone of the request's session.
2. The first dispatch function of a unit of work runs on `spawn_blocking`.
3. Each hosted effect runs its async call with `handle.block_on(context.scope(..))` on the Roc
   thread.
4. A dispatch function that a Roc thread calls runs inline inside `tokio::task::block_in_place`.
   `next.run!` and a listener are such calls. The host keeps the captured contexts as a stack.
5. The seeder runs inline with `block_in_place` on the seeding task. A `spawn_blocking` thread
   cannot join the seeding transaction.
6. The first dispatch function of a command runs inline with `block_in_place` on the command task.
   The console effects borrow the `&mut Console` of that task, so a `spawn_blocking` thread cannot
   reach it.
7. The host registers each Roc listener with `listen_at_dispatch`, not `listen`. A plain listener
   waits for the commit.
8. While a transaction is open, each effect runs its call inside `tx.scope(..)`.
   `DB.transaction!` is Roc code over `db_begin!`, `db_commit!`, and `db_rollback!`. The host
   keeps the `AnyTransaction<'static>` in the thread-local context. Call `db::begin()` inside
   `context.scope(async { .. })`.
9. An effect that reads the Laravel clock, such as `Timestamp.now!()`, must run inside the captured
   context.

Consequences:

- One request holds one blocking thread at any middleware depth. The tokio blocking pool limit (512)
  bounds the Roc calls in flight.
- A Roc call cannot be cancelled. After a client disconnects, the host drops the result.
- The session effects need the session clone, because `SessionInternals::of` is not public.

The rejected mode runs the first dispatch function on the tokio worker inside `block_in_place`. It reaches
native throughput, but has a p99 3 to 6 times higher, doubles the threads and memory, and panics on
a `current_thread` runtime.

## 20. Pools

The framework identifies a route, a command, and a migration by a Rust type or a function pointer.
So each Roc item takes one slot from a fixed pool of const generic items. The host fills a static
table before `configure()`.

| Item | Pool | Size | Mechanism | Source |
| --- | --- | --- | --- | --- |
| Route | `roc_route::<N>` | 1,024 | `url::route(roc_route::<N>, params)` builds each URL | ADR 0006 |
| Command | `RocCommand<N>` | 256 | hand-written `clap` impls read the name and description from the table | ADR 0008 |
| Migration | `step::<N>` | 1,024 | each step replays migration `N`; `Cache.tables` and `Queue.tables` call the framework table functions | ADR 0011 |

- The Application check owns each pool limit.
- A command slot costs about 3 KB in the release binary.
- The `build` argument of `Migrations::__new` is a hash of the Roc migration data. A changed
  migration then rebuilds the test database.
- Every migration step is `Step::Transaction`.

## 21. Hidden API and the version pin

The host depends on these hidden items of `laravel-rust`. It pins `=0.1.6`, so a change can only
arrive with a deliberate version change.

| Item | Used for |
| --- | --- |
| `Migrations::__new`, `__Migration::__new`, `__Step`, `__StepFuture` | migration registration |
| `__Seeder`, `__seed`, and the `inventory` crate 0.3 | the one seeder record |
| `UserProvider::__resolve` | the session guard provider with the table name from Roc |

## 22. Host parts by subsystem

| Subsystem | Host mechanism |
| --- | --- |
| Commands it replaces | `route:list` (name column), `make:migration` (writes Roc), `schema:dump --prune` (error), and the new command `test` |
| Errors | `Abort(status)` calls `laravel::abort`. `MissingEnv` is a logged 500. `Framework(failure)` renders the original error. The host keeps each error in a global store. Each dispatch function releases its handles when it ends. |
| Middleware | `next.run!` keeps the downstream response in the context of the dispatch function. `HostMiddleware.headers!` gives its headers to Roc. A `Downstream` reply sets the status and replaces the headers. The framework reads the body only for the handler, so in a Roc middleware `request.input` reads only the query string. |
| Diagnostics | Only when `ROC_THREADS=1`, the host prepends a global middleware that adds the header `x-roc-threads` with the peak of Roc threads of a request. No other build sends it. |
| Console | A command runs Roc inline with `block_in_place` on the command task. The effects `HostConsole.write!` and `HostConsole.quote!` use the console of that task. |
| Health | `routing.health` calls the framework `health(path)`. The check answers before any middleware. |
| Rows | A platform decode format, driven by the compiler-derived `parser_for`. A probe mode reads the column names and kinds from the record type. The host reads each column with `try_get::<Option<T>>` by that kind. |
| Writes | A second format turns a record into column and cell pairs. `insert_get_id`, then a second query reads the new row. The host selects only the model's columns. |
| Timestamp cell | `{ seconds : I64, nanos : U32 }`. `roc glue` 0.1.0 gives an `I128` payload a wrong Rust layout. |
| Auth | A host-written user type and provider. It selects `id`, `email`, `password`, `remember_token` from the Roc table. |
| Events | One host event type for every Roc event, routed by name. The payload crosses as JSON. A listener's Roc error keeps its tag through a thread-local slot. |
| Log | `tracing` with the fields as one JSON value. |
| Fake values | The `fake` crate, with the unique history in the host. In a test, the seed is an FNV-1a hash of the test name. |
| Testing | `panic = "unwind"`. The host catches each assertion panic at the effect boundary and silences the panic hook for it. Each test runs `configure(..).for_testing(cwd).refresh_database().create()` on a host multi-thread runtime with `Application::scope`. After a test, the host closes the pools of each connection before the application drops. The framework unlocks the test database when the application drops, so an open connection would hold a write into the next test. The gate reads `APP_ENV` from the process, then `.env.testing`, then `.env`. |

## 23. Performance

Apple Silicon, 10 cores, 64 connections, release builds with LTO. Source:
`prototype/bridge-cost/README.md`.

| Route | Native `example-app` | Roc host | Change |
| --- | --- | --- | --- |
| `GET /api/version` | 110,073 requests/s | 94,010 requests/s | -15% |
| `GET /`, cookie session | 39,417 requests/s | 33,229 requests/s | -16% |
| `GET /`, database session | about 2,000 requests/s | about 2,000 requests/s | not visible |

- Roc and the value conversion cost nothing that a load test can see.
- `users/find` on sqlite gave 59,597 requests/s at 34.7 MB of memory.
- A feature test takes 1 ms to 7 ms, a new application included.

---

# Part 4: status and scope

## 24. Proof status

**Run on the platform host** means `test.sh` in the platform repository runs it through the host,
from Roc. The default database is sqlite. `tests/postgres/parity.sh` runs `example-app` on
Postgres when `POSTGRES_CONTAINER` is set.

| Part | Status | Source |
| --- | --- | --- |
| App as data, dispatch by index, the handler type | run on the platform host | `examples/example-app/`, `test.sh` |
| `Response.json`, `Inertia.render`, shared props, fallback, `without_middleware` | run on the platform host; the pages equal the Rust `example-app` | `tests/inertia/parity.sh`, `examples/example-app/tests/` |
| App middleware, `next.run!`, the downstream status and headers | run on the platform host; one Roc thread at middleware depth 2 | `examples/proofs/tests/Routes.roc`, `tests/inertia/parity.sh` |
| The bridge rule, an inline dispatch function, `block_in_place` in a transaction | run on the platform host | `examples/proofs/tests/Events.roc`, the seeder steps of `test.sh` |
| Route pool, URL building, `route:list`, response modifiers | run on the platform host | `examples/proofs/tests/Routes.roc`, `test.sh` |
| `Request.header`, `route`, `input` | run on the platform host | `examples/proofs/tests/Routes.roc`, `examples/proofs/tests/Input.roc` |
| `Url.route!`, `Url.to!`, `Redirect.*`, `Response.text`, `.status`, `.header` | run on the platform host | `examples/proofs/tests/Routes.roc` |
| The health check | run on the platform host, sqlite and Postgres | `examples/example-app/tests/Api.roc`, `tests/postgres/parity.sh` |
| Model verbs, typed rows, `Hash.make!`, `DB.transaction!` | run on the platform host | `examples/proofs/tests/Reads.roc` |
| Migration pool, `migrate`, `migrate:fresh`, `migrate:status`, `schema:dump` | run on the platform host, sqlite and Postgres | `test.sh`, `tests/postgres/parity.sh` |
| Migration data, `Cache.tables`, `Queue.tables` | run on the platform host; the schema equals the Rust `example-app` schema on sqlite and on Postgres | `tests/migrate/expected-schema.sql`, `tests/postgres/parity.sh` |
| Factory, `Fake`, seeder, `db:seed`, `migrate --seed`, `migrate:fresh --seed` | run on the platform host, sqlite and Postgres | `test.sh`, `examples/proofs/tests/Factories.roc`, `examples/proofs/tests/Fakes.roc`, `tests/postgres/parity.sh` |
| Session guard, events, listeners in a transaction, `Log`, channels | run on the platform host | `test.sh`, `examples/proofs/tests/Events.roc` |
| Feature tests, assertions, test database | run on the platform host, sqlite and Postgres | `roc main.roc test` in both apps, `tests/postgres/parity.sh` |
| Command pool, `Console`, `Inspiring.quote!`, `Schedule`, `schedule:run` | run on the platform host | `test.sh` |
| The Application check | every rule of section 5 written and run | `tests/check/`, the `expect` lines of each module |
| `Config` sections, `Config.get!`, `Config.Database` replay, `Cors` | run on the platform host | `examples/proofs/tests/Sections.roc`, `tests/cors/preflight.sh`, `tests/postgres/parity.sh` |
| `Session` effects | run on the platform host | `examples/proofs/tests/Sessions.roc` |
| `request.validate!`, `request.validate_with!`, input types, `Rule`, the 422 JSON, the redirect back with errors and old input | run on the platform host | `examples/proofs/tests/Validation.roc`, `examples/proofs/tests/InputTypes.roc`, the `expect` lines of `platform/Rule.roc` |
| `error_page` | run on the platform host | `examples/example-app/tests/Welcome.roc` |
| `Laravel.Failure` as a host handle | run on the platform host | `examples/proofs/tests/Failure.roc` |
| Postgres | run on the platform host; `example-app` equals the Rust `example-app` | `tests/postgres/parity.sh` |
| An event dispatched by Rust code into a Roc listener | not in scope: an app has no Rust code | |
| A `current_thread` runtime | not in scope: `Application::run()` and the command `test` build a multi-thread runtime | `prototype/bridge-cost/` |

## 25. Settled differences between the sources

The sources disagree in these places. The spec takes the later decision.

| Topic | Earlier text | The spec |
| --- | --- | --- |
| Laravel version | `Laravel.version` | `Laravel.version!()`, as every prototype ran it |
| Error union | `Abort` plus one tag per subsystem | `[Abort(U16), MissingEnv(Str), Framework(Failure)]` (ADR 0005) |
| Command name checks | the host checks at start | the Application check, except a framework name (ADR 0008) |
| Pure tests | the host runs them first | two commands: `roc test main.roc`, then `roc main.roc test` |
| Auth provider | `auth = Auth.provider` | `auth = Auth.provider()` |
| `Failure` | the prototypes hold the message | an opaque host handle (ADR 0005), or a message that the platform finds in Roc |
| `Inertia.Options.error_page` | `Str ?? ""` | `Str` with no default, because the options are a plain record |
| Middleware and the downstream response | the status and headers can be read and changed | as the earlier text, with `response.find_header`; the body stays in the host |
| Zero-argument effects | `Inspiring.quote! : {} => ..` | `()`, as `Laravel.version!()` and `Config.app!()` ran |
| `config` field type | not named | `Application.Sections`, because a nested type named `Config` collides with the module `Config` |
| `Cache.tables` type | an opaque step list | a `List(Schema)` that the host maps to the framework table function |

## 26. Known limits

- A Roc `crash` ends the process.
- A handler cannot run two effects at the same time.
- An app has at most 1,024 routes, 256 commands, and 1,024 migrations.
- Each first dispatch function of a unit of work costs one thread hop.
- A typing error in a route name is a failure at run time.
- A wrong filter column, a missing column, or a model that does not match the migrations fails at
  the first run. A feature test finds it.
- Two event types with one name fail at the first dispatch.
- An app cannot tell one database error from another.
- The host depends on hidden API of `laravel-rust`, pinned to `=0.1.6`.
- The only target is macOS on Apple Silicon, with a platform sysroot from `MacOSX26.5.sdk`.
- The app developer needs Rust to build the host.

## 27. Out of scope

The scope is the features that `example-app` uses. These are out of scope. Where a type must not
prevent a later addition, the line says so.

- Framework features that `example-app` does not use: queues, mail, cache, notifications, search,
  and others.
- Frontend authoring in Roc, TypeScript prop types from Roc types, and hot reload of Roc code.
- `.middleware(..)` on a route or group, and exclusion of an app middleware. Both need an identity
  for app middleware. The `Middleware` type must not prevent them.
- `request.route_name()` and `route_is`.
- Lazy, optional, deferred, merge, once, scroll, and live props, and large integer precision. The
  `Inertia.Page` type must not prevent `Inertia.render(..).defer(..)`.
- The session methods `pull`, `now`, `reflash`, `keep`, `all`, `flush`, `old`, and
  `Redirect.to(..).with(..)`. The `Redirect` type must not prevent `.with`.
- A schema squash in Roc, `schema:dump --prune`, a `down` migration, and
  an effectful migration body. `Migration` is opaque, so `Migration.run(name, migrate!)` can come
  later.
- Command arguments and options, exit codes, tables, prompts, progress bars, `Schedule.call`, and
  the `laravel` CLI. `Command.Input` is opaque, so arguments do not change the body type.
- The `DB.table` chain, rows with no model, the verbs `update`, `delete`, `all`, `count`,
  ordering, and limits. `where` is a reserved word in Roc, so a chain needs a
  different name.
- A database error tag that an app can read, and model events.
- A nested `DB.transaction!` (a savepoint) and `next.run!` inside a Roc transaction. The host store
  must not prevent a savepoint.
- Named seeders and `db:seed <name>`.
- The factory features `make`, relations, sequences, and a direct state method.
- The auth effects `Auth.user!`, `check!`, `attempt!`, `login!`, `logout!`, `Hash.check!`,
  `Session.regenerate!`, `invalidate!`, `token!`, and the auth pages. The host user type must not
  prevent them.
- Queued listeners, typed broadcast events, presence channels, and `Broadcast.send!`.
- The test helpers `with_session`, `attach`, `with_ip`, `token`, and `cookie`; the database assertions and `has`, `missing`,
  `prop`; each subsystem fake; `Fake.seed!`, `Test.seed!`, parallel tests, and a test filter.
- Schedule methods with a `Weekday` or a list argument, such as `weekly_on` and `days`.
- A check that a model's columns match the migrations.
- Changes to or forks of `laravel-rust`.
- Packaging, distribution, prebuilt host binaries, other targets, documentation sites, and
  performance tuning.

## 28. What to build first

This order follows the proof status. Each step removes the largest open risk first. The platform
repository has built every step.

1. Fork `prototype/feature-test/` into the platform repository layout of section 17.
2. Build the `Laravel.Failure` host handle.
3. Run the migration data (`Schema`, `Table`, `Cache.tables`, `Queue.tables`) through the step pool.
4. Run the `Config` sections and the `Session` effects through the host.
5. Add the command pool, `Console`, `Inspiring`, and `Schedule`.
6. Add the middleware dispatch function, `error_page`, and the URL effects.
7. Write the full Application check.
8. Build `examples/example-app/` from Part 2, and run both test commands.
9. Run the app on Postgres.
