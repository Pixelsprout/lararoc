# Roc web prior art: pure and effectful splits

Research date: 2026-12-04. Local compiler: `roc` 0.1.0 (the Zig-based compiler, released 2026-11-30).

## Question

How do existing Roc platforms and libraries for web and command-line work split pure and effectful code?
Which patterns can a Laravel-style Roc platform with a Rust host copy?

## Method and evidence labels

- **[V-src]**: verified by reading the source at the stated commit.
- **[V-run]**: verified by running `roc check`, `roc test`, or `roc` 0.1.0 locally.
- **[V-doc]**: verified in the Roc language reference (`roc-lang/roc`, `docs/langref/*.md`, `main` on 2026-12-04).
- **[Inference]**: a conclusion drawn from the evidence. Nobody has tested it for this project.

Sources read (shallow clones, HEAD on 2026-12-04):

| Repo | Commit | Date |
| --- | --- | --- |
| `roc-lang/basic-webserver` | `02929fa` | 2026-11-28 |
| `roc-lang/basic-cli` | `56641b6` | 2026-12-01 |
| `roc-lang/http` (package) | HEAD, release 2.0.0 exists; platforms pin 1.0.0 | 2026-07 |
| `lukewilliamboswell/roc-ray` | `4501ae3` | 2026-12-03 |
| `lukewilliamboswell/roc-htmx-playground` | HEAD | 2026-07-31 |
| `lukewilliamboswell/roc-signals` | HEAD | 2026-12-03 |
| `lukewilliamboswell/roc-platform-template-rust` | `eb17ac6` | 2026-11-21 |
| `agu-z/roc-pg` | `de60d69` | 2025-06-17 |
| `Hasnep/roc-html` | HEAD | 2026-07-09 |

Experiment files: `/private/tmp/claude-501/s/733879081706/scratchpad/exp/{a,b,c,d}/` (temporary, not committed). Section 8 reproduces the important code.

## 1. Summary

1. Every current platform uses the same split. The host owns the loop. The app gives the host a small record of effectful callbacks. All decisions live in pure functions and nominal types that `expect` can test.
2. `basic-webserver` is the closest prior art. Its contract is `program = { init!, respond!, shutdown! }` with an immutable `Context`. It rejects a mutable `Model`.
3. Routing, validation, templating, and middleware are **not** in any Roc platform. `basic-webserver` lists them as non-goals. They are app code or package code in pure Roc. This is the gap a Laravel-style platform fills.
4. Fluent builders work today in pure Roc. Method-call syntax on nominal types gives `Response.from_status(200).with_body(...)`. A route table and a query builder in this style pass `roc test` on 0.1.0.
5. Effectful closures are values. A pure route table can hold `Request => Response` handlers. The table stays pure data until the host calls a handler.
6. `roc-pg`, `roc-html`, and the 2025 htmx demos use the old Rust-compiler syntax. Do not copy their syntax. Copy only ideas.

## 2. Compiler compatibility

| Project | Compiler | Evidence |
| --- | --- | --- |
| `basic-webserver` 0.22.0 / HEAD | New. Pins `roc: "0.1.0-RC2"`. | [V-run] `roc check examples/hello-web.roc` and `examples/todos.roc`: 0 errors, 1 version-pin warning on 0.1.0. `AGENTS.md`: "The old Rust-based compiler is no longer supported." |
| `basic-cli` 0.28.1 / HEAD | New. README asks for `nightly-2026-11-13` or later. | [V-run] `roc check examples/sqlite-basic.roc`: 0 errors on 0.1.0. |
| `roc-lang/http` | New. | [V-run] `roc test examples/tests.roc`: 6 tests pass. |
| `roc-ray` | New. Follows the latest nightly. | [V-run] `roc check examples/hello_world/main.roc`: 0 errors. |
| `roc-platform-template-rust` | New. | [V-src] Uses `Try`, `match`, `hosted`, `targets`. |
| `roc-signals` | New (nightly). | [V-src] header syntax only. Not run. |
| `roc-htmx-playground` | New syntax, but stale. Pins `basic-webserver` 0.15.0. | [V-run] `roc check src/main.roc` on 0.1.0: 91 errors (63 "missing method", 23 "type mismatch"). The architecture is useful. The code does not compile today. |
| `roc-pg` | **Old only.** | [V-src] `Result`, `|>` chains with whitespace application, `{ Pg.Result.combine <- ... }`, `.tar.br` platform URLs. [V-run] 71 errors. Last commit 2025-06-17, message "Remove query builder :(". |
| `roc-html` | **Old only.** | [V-src] `module [...]` header. [V-run] 1496 errors. |
| `roc-htmx-tailwindcss-demo`, `roc-tui`, older boswell templates | Old (last push 2025-01 to 2025-03). | [Inference] from push dates. Not cloned. |

### Old syntax versus current syntax

| Topic | Old (Rust compiler). Do not use. | Current (Zig compiler, 0.1.0) |
| --- | --- | --- |
| Fallible result | `Result a err` | `Try(a, err)` |
| Branching | `when x is` | `match x { A => ... }` |
| Lambda | `\x -> ...` | `|x| ...`, blocks in `{ }` |
| Type application | `List Str` | `List(Str)` |
| Module header | `module [a, b]`, `interface` | Type module: file `Foo.roc` must define `Foo :=` or `Foo ::` |
| Abilities | `implements Eq` | Static dispatch, `where [a.to_str : a -> Str]` |
| Opaque type | `Foo := ...` plus `@Foo` | `Foo :: ...` (opaque), `Foo := ...` (nominal, visible) |
| Record builder | `{ f <- a: x, b: y }` | `{ a: x, b: y }.Type`, which calls `Type.map2` |
| Record update | `{ r & f: v }` | `{ ..r, f: v }` |
| Effects | `Task`, `!` suffix sugar on `Task` | `=>` arrow and `!` name suffix. No `Task` type. |
| Web app entry | `app [Model, init!, respond!]` | `app [Context, program]` with `program = { init!, respond!, shutdown! }` |
| Platform header | `requires {} { main : ... }`, `provides [main_for_host]` | `requires { ... }`, `provides { "symbol": fn! }`, `hosted { "symbol": Host.fn! }`, `targets: { ... }` |
| Strings | `"\(x)"` then `"$(x)"` | `"${x}"`, multiline with `\\` line prefixes |

All "current" rows: [V-src] in the template and both `roc-lang` platforms, and [V-run] in section 8.

## 3. Platform by platform

### 3.1 `roc-lang/basic-webserver` (Rust host: Hyper + Tokio)

**Entry point** [V-src `platform/main.roc`]:

```roc
platform "webserver"
	requires {
		[Context : context] for program : {
			init! : () => Try({ config : Server.Config, context : context }, [Exit(I64), ..]),
			respond! : Server.Request, context => Try(Server.Outcome, [ServerErr(Str), ..]),
			shutdown! : Server.ShutdownReason, context => Try({}, [Exit(I64), ..]),
		}
	}
	provides {
		"roc_init_for_host": init_for_host!,
		"roc_respond_for_host": respond_for_host!,
		"roc_shutdown_for_host": shutdown_for_host!,
		...
	}
```

The app writes `app [Context, program] { pf: platform "...", http: "..." }`.

**Loop owner**: the host. The host accepts connections, enforces limits, and calls `respond!` once per request. Calls can run concurrently. Each call is synchronous on one host thread [V-src `design.md`, "Request handling"].

**State** [V-src `design.md`, "Architectural boundaries" and "Deliberate non-goals"]:

- `init!` runs once and returns `Server.Config` plus an immutable `Context`.
- The platform wrapper puts `Context` in a `Box`. The host keeps the box for the server lifetime.
- There is no mutable `Model`. The design rejects a global reducer because it adds a serialization point and does not extend to many processes.
- Durable state belongs in SQLite or an external service.
- `Context` can hold opaque host capabilities, for example `Sqlite.Db`. The value looks immutable in Roc. The host owns the real pool.

**Request** [V-src `platform/Server.roc`]: `Server.Request` is a nominal record with pure accessors `method()`, `headers()`, `target()`, `authority()`, `body()`. The body is a request-scoped stream capability. Reading is effectful: `request.body().with_limit(64 * 1024).read_all!()?`. `with_limit` is pure.

**Response** [V-src]: `respond!` returns `Server.Outcome`, a nominal tag union. It is data, not an action:

```roc
Outcome := [
	Respond(Response.Response),
	Stream(Sse.Source),
	ServeFile({ files : FileRoot, relative : RelativeFile, disposition : ..., cache : ... }),
	StopAfter({ response : Response.Response, exit_code : I64 }),
]
```

The app builds the value with pure functions (`Server.respond`, `Server.file_response`, `Server.stream`, `Server.stop_after`). The host validates the response and owns framing, compression, and file transfer.

`Response`, `Request`, `Method`, and `Header` come from the shared `roc-lang/http` package, so other packages see the same nominal types. `Response` is a pure fluent builder: `Response.from_status(200).add_header(k, v).with_body(bytes)` [V-src, V-run].

**Config as a pure builder** [V-src]: `Server.Config` is an opaque-style nominal type built by chaining: `Server.default_config.with_listen({...}).with_access_log(...).with_metrics(...)`. The doc comment gives the reason: builders let the platform add settings without breaking app record construction.

**Errors** [V-src `platform/main.roc`]:

- Each callback returns `Try` with an **open** error union (`[ServerErr(Str), ..]`). The app can return any tag.
- The wrapper logs an unhandled `respond!` error with `Str.inspect` and returns a 500 response.
- An unhandled `init!` or `shutdown!` error exits with code 1. `Exit(code)` sets the code.
- Platform effects return closed, typed unions, for example `Server.Body.Err : [TooLarge({...}), Timeout, ClientDisconnected, ...]`.

**Routing** [V-src `design.md`, "Routing"; `examples/todos.roc`]: host-native routes exist only for static mounts, liveness, readiness, and metrics. The app declares them as data in `Server.Config`. All other routing is app code:

```roc
path_parts = Str.split_on(raw_path, "/")
match path_parts {
	["", ""] => Ok(html_response(200, todo_html))
	["", "todos"] => route_todos!(db, req)
	_ => Ok(text_response(404, "URL Not Found (404)"))
}
```

**Database** [V-src `platform/Sqlite.roc`, `examples/todos.roc`]:

- `Sqlite.open!(Sqlite.default_config(path))` in `init!` returns an opaque `Sqlite.Db`. The host owns a bounded pool.
- `Sqlite.execute!`, `Sqlite.query!`, and `Sqlite.query_many!` take `{ db, query, params, limits }`.
- `params` is a plain record. The compiler-derived `encoder_for` binds it to `:name` markers.
- The row type is inferred from the annotation (`stored : List(StoredTodo)`). The compiler-derived `parser_for` decodes it.
- `Sqlite.begin!(db, mode)` returns a `Transaction` with `execute!`, `query!`, `commit!`, `rollback!`.
- Query limits (bytes, rows, timeout) are explicit data.
- There is no query builder and no ORM. "A universal database abstraction" is a listed non-goal.

**Other effects** [V-src]: `Http.send!`, `Cmd`, `File`, `Path`, `Env.var!`, `Tcp`, `Stdout.line!`, `UnixTime.now!`, `Sleep`. Each one is a `hosted` function in `Host.roc`, wrapped by a public type module.

**SSE as data** [V-src `docs/sse.md`]: `Sse.unfold!(initial, |state| ...)` gives the host a state plus a transition closure. Each step returns `Emit({ event, state, wake })`, `Wait(...)`, or `End`. The host owns timers and backpressure. This is the "app as data" pattern inside a web platform.

**Pure and testable** [V-src, V-run]:

- `Html.roc` (pure node tree, `Html.render`, escaped text by default), `Attribute`, `Url`, `MultipartFormData` parsing, `Server.Config` builders, `Outcome` constructors, SQLite encoders and decoders.
- Top-level `expect` blocks sit at the end of the module (`Html.roc`, `Sqlite.roc`, `SplitList.roc`). `roc test platform/Html.roc` passes 4 tests on 0.1.0.
- `respond!` itself is not unit-testable with `expect`. The repo tests it with a Python HTTP suite.

### 3.2 `roc-lang/basic-cli` (Rust host)

**Entry point** [V-src `platform/main.roc`]:

```roc
platform ""
	requires {
		main! : List(OsStr) => Try({}, [Exit(I32), Interrupted, ..])
	}
	provides { "roc_main": main_for_host! }
```

**Loop owner**: the app. The host calls `main!` once. `main_for_host!` maps `Ok({})` to 0, `Err(Exit(code))` to `code`, and any other error to a stderr line plus exit 1.

**State**: none. The app threads values through its own functions.

**Errors** [V-src `examples/error-handling.roc`, `platform/Stdout.roc`]:

- Each effect returns a small typed union, for example `Stdout.line! : Str => Try({}, [Interrupted, StdoutErr(IOErr)])`.
- `?` returns early. `? |err| Tag(err)` wraps the error. `?? default` supplies a fallback.
- Error tags carry context: `PathErr(NotFound, path)`.
- A trap: a tag union that crosses the host boundary is closed. Each public wrapper rebuilds the union with a `match` so callers get an open row that `?` can merge. See `widen_stdout_err`.

**Database** [V-src `platform/Sqlite.roc`]. This API is newer than the `basic-webserver` one and is the more interesting model:

- `Sqlite.open!(path, { mode: ReadOnly })`. `OpenOptions` uses defaulted fields, so `{}` takes every default.
- A string literal **is** a `Query`. `Query` defines `from_quote` and `from_interpolation`. Each `${...}` must be a `Sqlite.Value` and becomes a bound parameter. A `${...}` inside SQL quotes is a compile-time error.
  `db.execute!("INSERT INTO todos (task) VALUES (${String(task)})")?`
- Row decoding is a pure value: `decode_todo = { id: Decoder.i64("id"), task: Decoder.str("task") }.Decoder`. The suffix calls `Decoder.map2`. `Decoder.map`, `map_try`, and `nullable` are pure combinators.
- `db.query_one!(query, decoder)`, `db.query_all!(query, decoder)`, `db.rows(query, decoder)` (a `Stream`).
- `db.transaction!(|| { ...; Ok({}) })` takes an effectful closure, commits on `Ok`, and rolls back on `Err`.

**Other effects**: `Http.send!(request, {})` (the request is a pure `http.Request` value), `File`, `Path` methods (`path.read_utf8!()`), `Env`, `Cmd`, `Tcp`, `Tls`, `Random`, `Utc`, `Sleep`.

**Pure and testable** [V-src]: 700+ top-level `expect` lines across `Path.roc` (238), `OsStr.roc` (94), `Duration.roc` (83), `Url.roc` (67), `Utc.roc` (64), `Sqlite.roc` (52). Effectful behaviour is tested by example programs under `tests/`.

### 3.3 `roc-lang/http` (pure package)

[V-src, V-run] Four type modules: `Method`, `Header`, `Request`, `Response`. No effects. Each type has `from_*` constructors, read accessors, and `with_*` / `add_header` setters. `examples/router.roc` and `examples/mock_send.roc` show a pure `Request -> Response` handler tested without a server. The package runs on the built-in Echo platform (`app [main!] { http: "../package/main.roc" }`).

### 3.4 `lukewilliamboswell/roc-ray` (Zig host, raylib): "app as data"

**Entry point** [V-src `platform/main.roc`]:

```roc
requires {
	[Model : model, Msg : msg] for program : {
		init! : {
			config : List(Str) -> App.Config,
			run! : App.Io => Try(model, [Exit(I64), ..]),
		},
		update! : model, App.Input(msg), App.Io => Try(model, [Exit(I64), ..]),
		render! : model, Draw.Frame => Try({}, [Exit(I64), ..]),
	}
}
```

**Loop owner**: the host. It samples input, calls `update!`, then optionally `render!`. The host stores the model in a `Box` between cycles.

**Useful details** [V-src]:

- The `requires` record mixes a **pure** function (`config : List(Str) -> App.Config`) with effectful ones. The host reads window config before any effect runs.
- `App.Config` is a fluent pure builder: `App.default.with_title("...").with_size({...}).with_frame_pacing(Capped(120))`.
- Effects use **capability passing**. `App.Io` is an opaque authority that only the host can create. `io.files()`, `io.http()`, `io.sqlite()` are pure selectors. `Io.stub` exists for tests and refuses every effect.
- `Input` is a pure value. Async work uses `Task.spawn!(input, || ...)`. The result returns later as a `Msg` in `input.messages`.
- The host checks each effect against the current phase (`init!`, `update!`, `render!`, task) and refuses illegal ones at run time.
- `docs/testing.adoc`: "an `expect` cannot call an effectful function such as `update!`. Keep the decisions `update!` makes in pure functions, and test those." The platform ships `App.Input.for_tests({})` with `with_*` methods and a `stub` for every resource type.
- Unions do not cross the host boundary in this platform. The wrapper converts flat records to typed unions in Roc.

### 3.5 `lukewilliamboswell/roc-signals` (browser, WebAssembly)

[V-src README and header only] `requires { [Store : st] for main : Engine.Program(st) }`. The app is a pure value. The README says: "Shared state is written by decisions, pure functions that return their writes" and "Decisions are tested as functions with `expect`." A JavaScript runtime performs the effects the engine requests. This is the fully declarative end of the spectrum: effects described as data.

### 3.6 `lukewilliamboswell/roc-htmx-playground` ("Enquiry CRM"): a real app on `basic-webserver`

[V-src; does not compile on 0.1.0] 11,455 lines of Roc. It shows how a larger web app layers pure and effectful code. `docs/development.md` states the structure:

```text
Route -> main dispatch -> Handler -> Domain
                              |-> Store -> SQLite
                              `-> View  -> HTML
```

| Layer | Module examples | Purity |
| --- | --- | --- |
| Route | `Route.roc`: `Route := [Visit(Location), Post(PostAction), Serve(Asset)]`, `Route.parse`, `Page.to_href` | Pure. Typed routes give URL generation and parsing from one type. 6 `expect`s. |
| Domain | `Company.roc`: `Company := {...}.{ Id :: Str.{ from_str : Str -> Try(Id, [InvalidCompanyId]) }, Name :: Str.{...} }` | Pure. Opaque validated values. 7 `expect`s. |
| View | `CompanyView.page({ actor, companies, filter })` | Pure. Returns HTML. |
| Store | `CompanyStore :: { db : Sqlite.Db }.{ list! : CompanyStore, Company.Filter => Try(List(Company), Sqlite.QueryError) }` | Effectful. Raw SQL plus `Company.from_storage`. |
| Handler | `CompanyHandler.page! : CompanyStore, Actor, Company.Filter => Try(Response, AppError)` | Effectful, thin. Calls a store, then a pure view. |
| Composition root | `main.roc`: `Context := { db, companyStore, personStore, ... }` | `init!` builds stores. `respond!` parses the route, resolves the session, dispatches. |

Errors: each handler returns `Try(Response, AppError)`. One function maps `AppError` to an HTTP response. Middleware (auth, logging) is plain function composition inside `respond!`.

### 3.7 `agu-z/roc-pg` (old compiler)

[V-src] A PostgreSQL client in pure Roc on top of the platform's TCP effect. The protocol encoding and decoding are pure. Only `Pg.Client.connect!` and `Pg.Client.command!` are effectful. Commands are data: `Pg.Cmd.new(sql) |> Pg.Cmd.bind([...]) |> Pg.Cmd.expect_n(decoder)`. The author removed the type-safe query builder in the last commit and says in the README that it never got far enough for a real app. The idea (command as pure data, one effectful `command!`) matches `basic-cli` `Query` + `Decoder`. The syntax is obsolete.

### 3.8 `roc-platform-template-rust` (local reference clone)

[V-src] The minimal shape: `requires { main! : List(Str) => Try({}, [Exit(I32), ..]) }`, three hosted functions in `Host.roc`, public wrappers `Stdout`, `Stderr`, `Stdin` that rebuild the error union. `examples/all_roc_syntax/main.roc` is the syntax reference. Some of its comments are stale: the file says `?` and `??` are unimplemented, but both work on 0.1.0 [V-run].

## 4. Cross-cutting patterns

| Concern | Pattern used by current platforms |
| --- | --- |
| Entry | A record of callbacks named in `requires`, usually with a `for` clause that binds the app's state type. |
| Loop | The host owns the loop for servers and UIs. The app owns it only for CLI. |
| App state | Web: immutable `Context` from `init!`, boxed by the platform wrapper. UI: `Model` returned from `update!`. |
| Request | Nominal value with pure accessors. Stream bodies are capabilities with effectful reads. |
| Response | Pure data returned from the callback. The host interprets it. |
| Config | Pure fluent builder returned from `init!` (or a pure `config` function). |
| Effects | `hosted` functions in an internal `Host` module, wrapped by public type modules. Opaque handles (`Box(U64)` inside an opaque type) for host resources. |
| Errors | Closed typed unions from effects. Open union (`..`) on the app callback. The wrapper logs unknown errors with `Str.inspect` and maps them to 500 or exit 1. |
| Testing | Pure modules carry top-level `expect`s. Effectful callbacks are tested end to end. |

## 5. Current Roc conventions that matter for API design

### 5.1 Modules

[V-doc `modules.md`]

- A type module is a file with a capitalized name. `Url.roc` must define a top-level nominal type `Url :=` or `Url ::`. A type alias (`:`) does not satisfy the rule.
- Other modules see **only** that type and the items in its `.{ ... }` block. Top-level helpers outside the block are private.
- So the convention is one public type per file, with nested types as associated items: `Url.ParseErr`, `Server.Config`, `Sqlite.Decoder`. Nesting depth is unlimited.
- A namespace with no data is a "void module": `Util :: [].{ ... }`. `Server`, `Sqlite`, `Stdout`, and `Host` all use this form.
- Alias modules are planned for after 0.1.0. They do not exist yet.
- Cyclic imports are not allowed.
- Platform modules can declare hosted functions (signature, no body). Hosted functions must be effectful. Type variables in a hosted signature can appear only inside `Box`.
- An app can pin the compiler: `roc: "0.1.0"`. A mismatch is a warning.
- A headerless app, or `app [main!] { pkg: "..." }` without a platform, gets the built-in Echo platform with `echo!`. This lets a pure package run examples and tests without a host [V-run].

### 5.2 Static dispatch and method calls

[V-doc `static-dispatch.md`, V-run]

- `value.method(a, b)` means `Type.method(value, a, b)`, resolved at compile time from the type of `value`. This replaces abilities.
- Generic code uses `where` clauses: `stringify : a -> Str where [a.to_str : a -> Str]`.
- Well-known methods the compiler uses: `is_eq`, `to_hash`, `to_inspect`, `parser_for`, `encoder_for`, `map`, `map!`, `iter`, `from_numeral`, `from_quote`, `from_interpolation`, `map2`.
- A nominal type opts in to a derived method with `is_eq : _`. Structural types get them automatically.
- `to_inspect` controls what `Str.inspect` prints. Platforms use it to hide host handles.
- `a |> f(b)` still exists. It calls a function that is **not** a method, with `a` as the first argument. `"hi"->shout()` also works [V-run]. The template comment that says "pizza operator is gone" is wrong for 0.1.0. Prefer method calls for a public API.
- Built-in `Json.parse` and `Json.to_str` work with derived `parser_for` / `encoder_for` [V-src `examples/todos.roc`].

### 5.3 Nominal and opaque types

[V-doc `types.md`, `records.md`]

- `Foo := backing` is nominal. Other modules can construct and destructure it.
- `Foo :: backing` is opaque. Only the defining module sees the backing type. Use it for validated values and host handles.
- Construction: `Point.{ x: 1, y: 2 }`, `Distance.(26)`, `Color.Red`. With a type annotation, a record or tag literal needs no prefix.
- A plain structural record does not convert to a nominal record through a function annotation. Write the nominal name in the annotation.
- Optional fields: `label ?: Str`, read with `.?label`, which returns `Try`.
- Defaulted fields on nominal records: `retries : U8 ?? 3`. The caller writes `RequestOptions.{}` or passes `{}` where the type is known. `basic-cli` uses this for every options argument [V-run].
- No shadowing. A parameter that has the same name as a sibling method in the `.{ }` block gives a "duplicate definition" warning [V-run]. Choose parameter names with care.

### 5.4 Record builders

- The old `{ f <- ... }` syntax is gone.
- Current form: `{ a: x, b: y }.Type`. The compiler combines the fields with `Type.map2` [V-src `basic-cli/platform/Sqlite.roc`; V-run section 8.2].
- I did not find this feature in the langref pages I read. The evidence is the `basic-cli` source and the local experiment.
- Use it for applicative values: decoders, validators, form parsers, config readers.

### 5.5 Errors

[V-doc `errors.md`, V-src]

- `Try(ok, err)` with a tag union for `err`. Unions merge by structure, so `?` composes errors from different calls.
- `expr?` returns early on `Err`. `expr ? |e| Wrap(e)` and `expr ? Wrap` map the error. `expr ?? default` gives a fallback.
- Open union: `[Exit(I32), ..]`. Use it on the platform side of `requires` so the app can add tags.
- `_` in a return annotation lets the compiler infer the error union: `=> Try(Response, _)`.
- Unions that come from the host are closed. Rebuild them in the Roc wrapper (section 3.2).

### 5.6 Purity rules

[V-doc `functions.md`; V-run section 8.3]

- Pure functions use `->`. Effectful functions use `=>` and a name that ends in `!`.
- A pure function that calls an effectful function is a **type error** when annotated ("This function is effectful, but a pure function is expected").
- An effectful function without `!` in its name is a **warning**.
- An `expect` that performs an effect is a compile error ("effectful expect").
- Top-level constants cannot perform effects. The compiler evaluates top-level values at compile time.
- There is no effect polymorphism. A higher-order function needs two versions (`map` and `map!`).
- A record field that holds an effectful function is named with `!` (`handler!`, `run!`, `init!`).
- Every effect traces back to a `hosted` function. The standard library has no I/O.
- Changing wrong purity annotations from errors to warnings is planned for after 0.1.0.

## 6. Can pure Roc imitate Laravel's fluent builders?

Yes. [V-run] on 0.1.0. See section 8.1.

What works:

- `Route.table().get("/", home!).get("/users", users!).prefix("/api")`: a pure value. `expect routes.entries().len() == 2` passes even though the table holds effectful closures.
- `Query.table("users").where_eq("active", "1").order_by("name").limit(10).to_sql()`: pure, testable. Only the final `get!(db)` needs an effect.
- `Response.from_status(200).add_header(...).with_body(...)`: already shipped by `roc-lang/http`.
- A SQL or HTML literal type with `from_interpolation` gives safe `"... ${value} ..."` templates with compile-time checks.
- A validator built with the record-builder suffix gives `{ name: V.required("name"), age: V.int("age") }.Validator`.

Limits [V-run unless marked]:

- No facades and no ambient state. `DB::table(...)` with a hidden connection is impossible. The handler must receive `db` (from `Context`) or a capability (`io.sqlite()`), as in `roc-ray`.
- No effect polymorphism. A middleware combinator needs a fixed effectful handler type.
- One handler type per table. `Table(h)` is generic in `h`, but every entry has the same `h`. Typed route parameters need a uniform handler signature such as `Request, ctx => Try(Response, err)` plus a pure params accessor. [Inference]
- Update syntax: `{ ..q, field: v }` works inside a method of a nominal record. `Query.{ ..q, field: v }` is an error ("invalid nominal record"). The tag-wrapper form `|Config(c), v| Config({ ..c, v })` from `basic-webserver` also works.
- No reflection and no macros. Eloquent-style models need explicit records, derived `parser_for`, or a record-builder decoder. [Inference]
- No method overloading and no optional positional arguments. Use a defaulted-field options record.

## 7. Implications for the Laravel-style platform

All items in this section are [Inference].

1. Copy the `basic-webserver` contract. Use `program = { init!, respond!, shutdown! }` with `[Context : context] for program`. The host (Laravel Rust framework) owns the server loop.
2. Consider a pure `routes` or `config` field in the `requires` record, as `roc-ray` does with `init!.config`. The host could then read a pure route table once at start and dispatch natively. Risk: the host must call Roc closures stored in data. `roc-ray` passes boxed closures (`Box.box(task!)`) across the boundary, and `Sse.unfold!` keeps a transition closure, so prior art exists. Nobody has tested a list of route closures across the boundary.
3. The safer first step keeps routing in Roc. `respond!` calls a pure `Router.match(table, request)` that returns the handler, then calls the handler. This needs no new host ABI.
4. Make these parts pure data: route table, middleware list, config, request accessors, validation rules, query builder, SQL text plus bindings, views and HTML, response, redirects, cookies to set, typed routes for URL generation.
5. Make these parts effectful `!` functions: handlers, body reads, database execution, transactions, outbound HTTP, session and cache stores, time, randomness, logging, queue dispatch.
6. Return responses as data, including "host-native plans" such as file downloads and streams, like `Server.Outcome`.
7. Pass the database as an opaque handle in `Context`. Offer `db.transaction!(|| ...)`.
8. Put shared pure types in a package (like `roc-lang/http`) so that the app, the platform, and future packages agree on nominal types. A pure package also runs under the Echo platform for fast `roc test`.
9. Rebuild every host error union in the Roc wrapper. Give the callback an open error union and map unknown errors to 500 with a log line.
10. Ship test helpers: `Request.for_tests(...)` with `with_*` methods, and stubs for opaque handles, as `roc-ray` does.
11. Layer the example app as Route, Handler, Domain, Store, View (section 3.6).

## 8. Experiments run on roc 0.1.0

### 8.1 Route table with effectful handlers, and a query builder

`Route.roc`:

```roc
Route := [].{
	Table(h) :: { entries : List({ method : Str, path : Str, handler! : h }) }.{
		get : Table(h), Str, h -> Table(h)
		get = |t, path, handler!| Table.{ entries: t.entries.append({ method: "GET", path, handler! }) }

		prefix : Table(h), Str -> Table(h)
		prefix = |t, p| Table.{ entries: t.entries.map(|e| { ..e, path: "${p}${e.path}" }) }

		entries : Table(h) -> List({ method : Str, path : Str, handler! : h })
		entries = |t| t.entries
	}

	table : () -> Table(h)
	table = || Table.{ entries: [] }
}
```

`Query.roc` (defaulted field, spread update inside a nominal record method):

```roc
Query :: { table : Str, wheres : List(Str), lim : U64 ?? 0 }.{
	table : Str -> Query
	table = |name| Query.{ table: name, wheres: [] }

	where_ : Query, Str -> Query
	where_ = |q, clause| { ..q, wheres: q.wheres.append(clause) }

	limit : Query, U64 -> Query
	limit = |q, n| { ..q, lim: n }
}
```

`main.roc` (Echo platform):

```roc
app [main!] {}

import Route
import Query

handler_home! : Str => Str
handler_home! = |name| {
	echo!("handling ${name}")
	"home:${name}"
}

routes : Route.Table(Str => Str)
routes = Route.table()
	.get("/", handler_home!)
	.get("/users", |n| "users:${n}")
	.prefix("/api")

main! = |_| {
	for r in routes.entries() {
		echo!("${r.path} -> ${(r.handler!)("x")}")
	}
	Ok({})
}

expect routes.entries().len() == 2
```

Result: `roc check` reports no errors. `roc test` passes. `roc main.roc` prints `/api/ -> home:x` and `/api/users -> users:x`. `routes` is a top-level constant that holds effectful closures.

### 8.2 Record-builder suffix, custom string literal, defaulted fields

```roc
Validator(a, err) :: { run : Str -> Try(a, err) }.{
	map2 : Validator(a, err), Validator(b, err), (a, b -> c) -> Validator(c, err)
	map2 = |first, second, combine| {
		f = first.run
		s = second.run
		Validator.{ run: |input| {
			a = f(input)?
			b = s(input)?
			Ok(combine(a, b))
		} }
	}
	...
}

both : Validator({ n : U64, up : Str }, [Never])
both = { n: Validator.len, up: Validator.upper }.Validator

Sql :: { text : Str, params : List(Str) }.{
	from_quote : Str -> Try(Sql, [BadQuotedBytes(Str)])
	from_quote = |t| Ok(Sql.{ text: t, params: [] })

	from_interpolation : List(Str) -> Try((Iter(Str) -> Sql), [InvalidInterpolation(Str)])
	from_interpolation = |segments|
		Ok(|ps| Sql.{ text: Str.join_with(segments, "?"), params: List.from_iter(ps) })
}

Opts := { per_page : U64 ?? 15, sort : Str ?? "id" }
```

Results:

- `q : Sql` with `q = "select * from users where name = ${name} and id = ${"7"}"` gives text `select * from users where name = ? and id = ?` and params `["o'brien", "7"]`.
- `both.run("abc") == Ok({ n: 3, up: "ABC" })` passes.
- `paginate({})` gives `15 by id`. `paginate({ per_page: 50 })` gives `50 by id`.
- `"hi" |> shout()` and `"hi"->shout()` both give `hi!`.

### 8.3 Purity checks

```roc
pure_calls_effect : Str -> Str
pure_calls_effect = |s| log!(s)        # error: type mismatch, effectful where pure expected

no_bang_but_effectful = |s| log!(s)    # warning: effectful function name must end in `!`

expect log!("x") == "x"                # error: effectful expect
```

## 9. Open questions

1. Can the Rust host hold a list of Roc closures from a pure `routes` value and call one per request? Prior art covers one boxed closure, not a table.
2. `roc glue` mis-sizes aggregates with unresolved type variables. `basic-webserver` uses `Exit(I64)` instead of `Exit(I32)` to avoid it (comment at the top of `platform/main.roc`). The Laravel platform must check its own `requires` types against this bug.
3. `roc-ray` states that unions do not cross its host boundary. `basic-cli` and `basic-webserver` do pass tag unions (`Try`, closed error unions). The exact ABI rule for the Rust glue needs a check in the template.
4. PostgreSQL or MySQL: no current-compiler client exists. The host must expose the Laravel Rust framework's database layer as hosted effects. `roc-pg` cannot be reused without a port.
5. The record-builder suffix is not in the langref pages read for this ticket. Confirm its status before the public API depends on it.

## 10. Source index

- `basic-webserver`: `platform/main.roc`, `platform/Server.roc`, `platform/Sqlite.roc`, `platform/Html.roc`, `platform/Host.roc`, `design.md`, `docs/sse.md`, `examples/hello-web.roc`, `examples/todos.roc`, `AGENTS.md`. <https://github.com/roc-lang/basic-webserver>
- `basic-cli`: `platform/main.roc`, `platform/Stdout.roc`, `platform/Sqlite.roc`, `platform/Http.roc`, `examples/error-handling.roc`, `examples/sqlite-basic.roc`, `README.md`. <https://github.com/roc-lang/basic-cli>
- `http`: `package/Response.roc`, `package/Request.roc`, `examples/router.roc`, `examples/mock_send.roc`. <https://github.com/roc-lang/http>
- `roc-ray`: `platform/main.roc`, `platform/App.roc`, `platform/Task.roc`, `docs/testing.adoc`, `docs/app-model.adoc`, `examples/hello_world/main.roc`. <https://github.com/lukewilliamboswell/roc-ray>
- `roc-htmx-playground`: `src/main.roc`, `src/Route.roc`, `src/Company.roc`, `src/CompanyStore.roc`, `src/CompanyHandler.roc`, `docs/development.md`. <https://github.com/lukewilliamboswell/roc-htmx-playground>
- `roc-signals`: `README.md`, `platform/main.roc`. <https://github.com/lukewilliamboswell/roc-signals>
- `roc-pg`: `README.md`, `examples/basic-webserver.roc`. <https://github.com/agu-z/roc-pg>
- Template: `/private/tmp/claude-501/s/733879081706/scratchpad/refs/tpl/platform/main.roc`, `docs/platform.adoc`, `examples/all_roc_syntax/main.roc`. <https://github.com/lukewilliamboswell/roc-platform-template-rust>
- Language reference: `docs/langref/{modules,platforms,functions,types,records,static-dispatch,errors,operators}.md` in <https://github.com/roc-lang/roc>.
- Releases: `roc` 0.1.0 (2026-11-30), `basic-webserver` 0.22.0 (2026-11-16), `basic-cli` 0.28.1 (2026-11-13).
