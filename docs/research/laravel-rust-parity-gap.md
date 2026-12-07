# Gap analysis: the Roc platform compared with Laravel Rust

Date: 2026-12-06. Versions: Roc 0.1.0, `laravel-rust` 0.1.6.

## Question

What can a developer do in Laravel Rust that a developer cannot do on this Roc platform? How much work closes each gap?

## Method

- The reference is the 70 feature documents in `laravel-rust-0.1.6/docs/` and the source of the `laravel-rust-*` 0.1.6 crates.
- Nine read-only agents compared one group of documents each with `platform/*.roc` and `host/src/*.rs`. They checked the code, not only the spec.
- I checked the most important claims again in the code. The section "Corrections and defects" lists them.
- The sizes measure scope and risk. This report gives no time estimates.

### Effort scale

| Size | Meaning |
| --- | --- |
| S | Expose an existing runtime API as a hosted effect, a Roc function, and a test. No design decision. |
| M | Make one Roc API design decision, then add the host plumbing and tests. |
| L | Build a new mechanism, such as a pool or an envelope type, or make several linked design decisions. |
| XL | Needs a `laravel-rust` change or fork, or Roc 0.1.0 cannot express it. |

### Blocker classes

| Class | Meaning |
| --- | --- |
| wrap | The runtime API exists. The work is to expose it. |
| design | The work is to find a Roc shape for the API: closures, typed rows, static records. |
| identity | `laravel-rust` needs one Rust type (`TypeId`) for each item. The host needs a pool or a name-routing envelope. |
| macro | `laravel-rust` offers the feature only through a macro or `inventory`. |
| roc | A Roc 0.1.0 limit, mostly "one effect at a time, and a Roc call cannot be cancelled". |
| tooling | Build, packaging, or distribution. |

## Summary

- The platform covers the `example-app` surface well. Most other developer-facing capabilities in the 70 documents are missing or partial. Of the 70 documents, only about 10 have most of their surface supported.
- **Almost no gap needs a fork.** Most gaps are "wrap" or "design" work. The `TypeId` problem has a known answer for most features: one host type that routes by name. Events already use this (`host/src/events.rs`).
- Five areas have no full parity path without a fork or a Roc change. The section "Hard limits" lists them.
- The section "Delivery order" puts the gaps into waves by dependency and lists the bottlenecks for parallel delivery.
- About 25 gaps need a design decision from a person. These decisions are the critical path.

### Effort by area

| Area | Laravel Rust documents | Status today | Design decisions for a person | Long tail |
| --- | --- | --- | --- | --- |
| HTTP: routing, requests, responses, middleware, cookies, errors | routing, requests, responses, handlers, middleware, urls, head, errors, rate-limiting, csrf, cookies | Basic routes, names, URLs, group middleware, JSON, text, and Inertia | Request body and nested input shape. Binary body. Middleware access to the downstream body | Streaming, Tower layers |
| Views, Inertia, session, validation | inertia, views, templates, session, validation | Eager Inertia props, shared props, basic session | Validation rule type and error flow. Deferred props against the pure `Response` | Live props, custom template filters |
| Database: queries, schema, migrations, pagination, Redis | database, queries, schema, migrations, pagination, redis | Equality `first`, one-row `create`, transactions, schema as data | Query chain DSL without `where`. Column `default` value payload. Paginator type | Joins, subqueries, dynamic rows |
| Models: relations, factories, seeding | models, model-relationships, factories, seeding | Find, create, factories, one seeder | Relation API and the eager-load result shape. Model hook record. Key types | Polymorphic relations |
| Auth: authentication, authorization, passwords, verification, social login, hashing, encryption | 7 documents | Session guard registered, the guard effects (ADR 0019), policies and `Auth.authorize!` (ADR 0021), `Hash.make!` | None for policies | Custom social providers |
| Queues, scheduling, processes, tasks | queues, scheduling, processes, tasks | Queue tables, scheduled commands | Job declaration and options | Workflows (prototype first, high risk) |
| Events, broadcasting, mail, notifications | events, broadcasting, websockets, notifications, mail, sms, slack | Explicit events and listeners, private channels | Mail message record. Notification channel record. Listener after-commit flag | Slack actions, custom channels |
| Cache, storage, HTTP client, utilities | cache, filesystem, http-client, strings, time, lottery | Cache table, `Timestamp.now!` | HTTP client request and response records | Feature flags and search (our own layers) |
| Console, testing, config, logging | console, testing, configuration, container, context, logging, tracing | Commands without arguments, feature tests, typed env, log levels | Command argument spec. Test assertion API | Parallel tests, custom spans |
| Tooling and distribution | installation, development, deployment, packages | macOS arm64 only, developer builds the host | None for the dev script and generators | Linux target, prebuilt host, Laravel Cloud (XL) |

## Cross-cutting enablers

These pieces unlock many gaps at once. Build them first.

1. **The query chain.** It returns many rows, takes operators, orders, limits, and counts. Add update and delete. It unblocks pagination, relations, scopes, soft deletes, and a search layer. The runtime builder `db::table` already has every method. The work is the Roc data shape, because `where` is a reserved word. M for the core.
2. **Middleware on one route or one group.** `Route::middleware` and `RouteGroup::middleware` take an instance (`laravel-rust-http/src/routing/router.rs:338,454,593`). The existing `RocMiddleware` value fits. It unblocks `Authenticate`, `Throttle`, `RequireVerifiedEmail`, and signed routes. S to M.
3. **The auth guard effects.** These are `Auth.id!`, `check!`, `attempt!`, `login!`, `logout!`, and `Hash.check!`. They unblock authorization, user-aware channel auth, `acting_as`, and the `current_password` rule. M.
4. **One job envelope type and the worker bridge.** The worker finds a job by its `NAME` string. The payload is JSON (`laravel-rust-queue/src/queue/job.rs:336`). One `RocJob { name, data }` type covers all Roc jobs. It unblocks queued mail, notifications, queued listeners, `schedule.job`, chains, and batches. M to L.
5. **Binary data across the boundary.** It unblocks uploads, downloads, file responses, storage, and HTTP client attachments. M.
6. **A richer Request.** Add the raw body, nested input, `url`, `host`, and `ip`. Validation needs nested input. M.
7. **A Mail subsystem.** `Message` is already an anonymous `Mailable`, so no type per mail is necessary. It unblocks password reset, email verification, and notifications. M.
8. **Fakes that filter by name.** Each framework fake asserts by Rust type, and all Roc items share one type. Each fake needs a name or predicate filter in the host. S to M per fake.

## Hard limits

These features have no full parity path without a fork or a Roc change.

| Feature | Why | Workaround |
| --- | --- | --- |
| Concurrency in one handler: `task::join`, `select`, parallel workflow steps, `timeout` around Roc code | roc: a handler runs one effect at a time, and the host cannot cancel a Roc call | Batch effects that run concurrently in the host, such as `Http.all!(requests)` |
| Tower layers, custom queue drivers, workflow stores, template engines, Rust service providers | Each needs a Rust trait implementation or generic type | None for apps with zero Rust. A forwarding host type is possible for a few of them |
| Feature flags through the framework | `const NAME`, `inventory`, and a scope `TypeId` (`laravel-rust-feature`). A pool slot cannot carry a stored name | Build our own flag layer on the public `FeatureStore` trait (L) |
| Search through the framework | `Searchable: Model + __Declared`, generated by `#[model(searchable)]`. Roc models are not `Model` types | Build our own indexer on the public `Engine` trait and `Index` (L) |
| Rows with no model on SQLite | `AnyRow::value` is `pub(crate)`. A copy of its type sniffing cannot tell bool or timestamp on SQLite | Typed rows through the Roc parser |
| Laravel Cloud | Cloud expects a Cargo build on Linux | None today |

These items need a pool, not a fork. They are L:

- Exclusion of one app middleware from a route (`without_middleware::<M>()` is keyed by type).
- Per-job options: `tries`, `timeout`, `backoff` (`Job::options()` is static, per type).
- Long-running commands (`LONG_RUNNING` is a const, per type).
- Migrations without a transaction (a second step variant per slot).

## Gaps by area

Each table lists the gaps, not the supported parts. "Supported" lists what works today.

### HTTP

Supported: GET, POST, PUT, PATCH, DELETE, any, fallback, route names, `Url.route!`, `Url.to!`, `route:list`, CORS, the health route, method, path, headers, flat input from query, form, and JSON after `TrimStrings` and `ConvertEmptyStringsToNull`, JSON, text, and Inertia responses, status, headers, redirects to a path, a route, or the intended page, handler outcome types `Inertia.Page`, `Redirect`, and `Response` (ADR 0024), group middleware with parameters, `without_middleware` for 3 built-ins, the route middleware `Authenticate` and `RedirectIfAuthenticated` on one route or a list of routes (ADR 0018), abort, CSRF, route model binding with `request.model!` for `I64` keys.

| Gap | Effort | Class |
| --- | --- | --- |
| App middleware on one route or group. The built-in route middleware is supported (ADR 0018) | S to M | wrap, identity |
| Exclude one app middleware from a route | L | identity |
| Prepend, replace, or remove built-in middleware. CSRF `except`, `EncryptCookies::except`, trusted proxies, security headers, body limit | M (all) | wrap |
| Throttle middleware, `rate_limit::attempt/hit/clear`, limit chosen per request | S + M | wrap, design |
| Route groups with a prefix, resource routes, redirect and view routes | S each | design (pure Roc) |
| `options`, `on(&[methods])`, domain routing | S each | wrap |
| Route model binding: supported for `I64` keys with `request.model!`. Other key columns, scoped child bindings, and the `Bound` argument remain | L (typed) | supported (`I64` keys) |
| Current route name, `route_is` | S | wrap |
| Request `url`, `host`, `ip`, `is_secure`, `bearer_token`, content negotiation | S | wrap |
| Raw and typed JSON body, nested input, arrays | M | design |
| Uploaded files | L | design |
| Change the request in middleware | M | design |
| Read the downstream response body in middleware | M | design |
| HTML response, 201 and 204 helpers, `Redirect.back`. `Redirect.intended` is supported (ADR 0019) | S each | wrap |
| File, download, and binary responses | M | design |
| Streamed responses, JSON streams, SSE | L | design |
| More than one cookie per response (see defects), cookie parser and builder | S | design |
| Signed and temporary URLs, `ValidateSignature` | S to M | wrap |
| Abort with a message or headers, app error with a status | S | wrap, design |
| Error handler: report, render, `dont_report` | M | design |
| Head metadata (title, Open Graph, JSON-LD) | M | design |
| Tower layers | XL | identity |

### Views, Inertia, session, and validation

Supported: `Inertia.render` with eager props, shared props, `error_page`, the Inertia page flash (`Response.flash`, ADR 0022), the root view with Vite, session `get`, `has`, `put`, `flash`, `forget`, every session driver through `.env`, the first cut of validation: `request.validate!` with `Required`, `Nullable`, `String`, `Email`, `Max`, `Min`, `Confirmed`, and `Unique`, the 422 JSON, the redirect back with errors and old input, and the Inertia `errors` prop.

| Gap | Effort | Class |
| --- | --- | --- |
| Validation: the other rules, custom messages, labels, named error bags | M | wrap, design |
| Validation: nested data, custom and async rules, password and file rules | M | design |
| Validation: `exists` rule, `unique` `ignore` | S | wrap |
| MiniJinja view responses, `share`, `fragment`, `with_html`, `exists` | S each | wrap |
| Custom template filters and functions | M | design |
| Deferred, optional, lazy, once, and merge props | M (markers S) | design |
| Live props | L | identity |
| `Redirect.with`, `with_input`, `with_errors`, `Inertia.location` | S each | wrap |
| History encryption, `clear_history`, SSR control | S | wrap |
| Session `pull`, `all`, `reflash`, `keep`, `now`, `flush`, `regenerate`, `invalidate` | S | wrap |
| Inertia page checks `component`, `has_count`, `equals`, and `flash` are supported (`assert_inertia!`). The other page checks, view assertions, and session assertions other than `assert_session_has_input` and `assert_session_missing_input` remain | M + S + S | supported (page checks) |
| Custom session store | M | design |

Validation needs no macro. `Rules::new().field(name, [Rule::...]).validate(&map)` is a runtime builder with about 80 rules (`laravel-rust-http/src/validation/mod.rs:1107`). `Rule::custom` takes a value, so one host rule type can call into Roc. The framework renderer of `InvalidInput` attaches the old input from the request.

### Database

Supported: connection from the env plus `add_connection`, the model verbs `find!`, `find_or_fail!`, `first_where!`, `create!`, the read query chain (`filter`, `filter_by` with 12 operators, `latest`, `oldest`, `order_by`, `order_by_desc`, `limit`, `offset`, then `get!`, `first!`, `count!`, `exists!`), update and delete of a row and of a chain, offset pagination (`paginate!` and the `Paginator(a)` JSON), `DB.transaction!`, typed rows of I64, Str, Bool, Timestamp, and Nullable, `Schema.create`, `alter`, `drop`, 26 column types, 7 modifiers, the foreign-key modifiers `constrained` and `cascade_on_delete`, migrations as data, `migrate`, `migrate:status`, `migrate:fresh --seed`, `schema:dump`, the cache and queue tables.

| Gap | Effort | Class |
| --- | --- | --- |
| Query chain: or-groups, group, having (the read chain is supported) | S after the chain | design, roc |
| Aggregates: `sum`, `min`, `max`, `avg` (`count` and `exists` are supported) | S | wrap |
| Upsert, increment, bulk insert (update and delete are supported) | S to M | wrap |
| Joins, unions, subqueries, raw expressions | L | design |
| Chunking and streaming | M | design |
| Raw SQL with typed results: `DB.select!`, `DB.statement!` | M | wrap, design |
| Queries on a named connection, pool options, read and write split | S | wrap |
| Database error tags that an app can read | M | design |
| Nested transactions (savepoints), retry on deadlock, `after_commit` | S + S + M | wrap, design |
| Row types: F64 (see defects), Decimal, Date, Time, Json, Uuid, binary | S each (Decimal and Date M) | wrap, design |
| Rows with no model | M | design (lossy on SQLite) |
| Column `default(value)` | S to M | design |
| Foreign keys: `references`, the other on-delete and on-update actions, `drop_foreign` | S to M | wrap |
| Composite and named indexes, full-text index, drop and rename index | S to M | design |
| Rename, drop, and change columns, rename table | S | wrap |
| More column types: decimal, enum, set, jsonb, ip, geometry, vector, morphs | S to M | wrap, design |
| Generated columns, check constraints | M | design |
| Raw SQL in a migration | S | wrap |
| Session, feature, and workflow framework tables | S each | wrap |
| Migration without a transaction | S to M | identity |
| Effectful migration body (backfill) | L | design |
| Pagination: `simple_paginate`, `cursor_paginate`, `page_name`, `with_query_string`, `appends` (`paginate` and its JSON are supported) | M | design |
| Redis commands, connection choice | S (core) / M (all) | wrap |
| Redis pipelines, pub/sub | M + S (publish) / L (subscribe) | design |

### Models

Supported: a model as a nominal record with a table, timestamps filled on create, factories with states and counts, effectful definitions that create parents, one transactional seeder, `db:seed`, `migrate --seed`, a fake generator with a seed per test, `Fake.sentence!` and `Fake.paragraph!`.

| Gap | Effort | Class |
| --- | --- | --- |
| Primary key other than `id: I64` | M | design |
| Enum and JSON value fields | M | design |
| Update, refresh, delete, soft deletes | M | wrap, design |
| `first_or_create`, upsert, replicate | S | wrap |
| Scopes | S after the chain | design |
| Model events and hooks | M | design |
| has one, has many, belongs to | M | design |
| belongs to many, `attach`, `sync`, `detach` | L | design |
| has-one-of-many, through relations | M | design |
| `has` and `where_has` | L | design |
| Eager loading | L | design, roc |
| `with_count`, `with_sum`, `with_exists` | M | design |
| Polymorphic relations | L | design |
| Factory `make`, sequences, `after_create`, bulk insert | S each | design, wrap |
| Factory relation helpers: `has`, `for`, `recycle` | M | design |
| More fake generators (`word!`, `paragraphs!`, `slug!`, and others), `Fake.seed!` | S | wrap |
| Named seeders, `db:seed --class` | M | macro, identity |
| `Test.seed!` | S | design |

Every model gap must use the host approach: the untyped `db::table` builder, typed rows in Roc, and Roc functions. The `laravel-rust` `Model` trait cannot be used. Eager loading is the hardest design problem: a Roc record is static, so a loaded relation must appear in the result type, such as `{ user, posts }`.

### Auth

Supported: a session guard over a user model with fixed columns, `Hash.make!`, a `PasswordHash` column, `BCRYPT_ROUNDS`, `APP_KEY`, key rotation through the env, and the guard effects `Auth.attempt!`, `login!`, `logout!`, `id!`, and `user!` in a route handler, an app middleware, or the Inertia share (ADR 0019). Policies: pure abilities that return `Auth.Access`, and `Auth.authorize!` (ADR 0021).

| Gap | Effort | Class |
| --- | --- | --- |
| `Auth.id!` and the current user (`Auth.user!`) are supported (ADR 0019). `check!` remains | S | supported (`id!`, `user!`) |
| `attempt!`, `login!`, and `logout!` are supported (ADR 0019). `remember` remains | M | supported (`attempt!`, `login!`, `logout!`) |
| `Authenticate` and `RedirectIfAuthenticated` middleware | Supported (ADR 0018) | wrap |
| Auth page marks: reset, verify. Login and home are supported, from the route names (ADR 0018) | S | identity (the route pool solves it) |
| `Hash.check!`, `needs_rehash` | S | wrap |
| Login throttle | M | wrap |
| Login field other than `email`, other user columns | S | design |
| Stateless request guard (API token) | M | identity |
| Policies with `Auth.Access` and `Auth.authorize!` are supported (ADR 0021). Gates, `can`, the `before` hook, `DenyWith`, and `DenyAsNotFound` remain | S each | supported (policies, `authorize!`) |
| Password reset: send link (needs Mail) | L | design |
| Password reset: token check and reset | M | wrap |
| Email verification: `MustVerifyEmail`, `verify`, `RequireVerifiedEmail` | M + S + S | identity, wrap |
| Social login: built-in providers | S to M | wrap |
| Social login: custom providers | L | design, identity |
| `encrypt_string` and `decrypt_string`, encrypted columns | S + M | wrap, design |
| `acting_as`, `assert_authenticated`, and `assert_guest` are supported. `assert_authenticated_as` remains | M | supported (except `assert_authenticated_as`) |

### Queues, scheduling, processes, and tasks

Supported: the jobs, failed jobs, and batch tables, `Schedule.command(..)` with the basic frequencies and cron, `schedule:run`, the framework `queue:*` and `workflow:*` commands.

| Gap | Effort | Class |
| --- | --- | --- |
| Define, dispatch, and run jobs: delay, queue, connection, after commit | M to L | identity (envelope), design |
| Per-job options: tries, backoff, timeout | M | identity |
| `release`, `fail`, `delete` in a job, the `failed` hook | S after jobs | wrap |
| Job middleware: rate limit, no overlap | M | design |
| Chains and batches with callbacks | L | design |
| Queue events, queue fake | M + M | identity, wrap |
| Schedule frequencies with a weekday or a list | S | wrap |
| Schedule `args`, `exec`, `shell`, constraints, overlap, `on_one_runner` | S each | wrap |
| Schedule hooks, `when`, `skip`, `Schedule.call` | M | design |
| `schedule.job(..)` | S after jobs | wrap |
| Run a process: args, path, timeout, env, input | S | wrap |
| Stream process output, signals, process pools | M | design |
| Process fakes | M | wrap |
| `sleep!` | S | wrap |
| Background work from a handler | M | design, roc |
| Workflows: define, start, steps, sleep, wait, resume | L to XL | identity (envelope), design, roc |
| Parallel workflow steps, `task::join`, `select`, `timeout` | XL | roc |

Workflows carry the highest risk. Their replay model suspends a step future, and a blocking Roc call cannot suspend. Prove this with a prototype before you plan it.

### Events, broadcasting, mail, and notifications

Supported: events with names, explicit listeners, `dispatch`, listeners inside a transaction, private channel authorization.

| Gap | Effort | Class |
| --- | --- | --- |
| Listener that runs after commit (see defects) | S | design |
| `dispatch_background` | S to M | wrap |
| Queued listeners | L | macro, identity |
| Event fake | M | identity |
| `Broadcast.send!` to a public, private, or presence channel, with options | S | wrap |
| Presence channels | S | wrap |
| Broadcast typed events | M | macro (avoidable) |
| `reverb:start` (a Cargo feature) | S | wrap |
| Mail: message, view, recipients, attachments, send, queue | M + S | design, wrap |
| Mail fake | M | identity |
| Notifications over mail, SMS, and Slack, queued notifications | M + S | design |
| Notification fake | M | identity |
| SMS send and fake | S + S | wrap |
| Slack messages and routes | M + S | design, wrap |
| Slack interactions, custom notification channels, custom mail transports | L each | macro, identity |

Notifications have no registry. One host `RocNotification` with runtime channels and one `RocNotifiable` cover every built-in channel.

### Cache, storage, HTTP client, and utilities

Supported: the cache table, `Timestamp.now!`, RFC 3339 output, timestamps in rows, store and disk names through `.env`.

| Gap | Effort | Class |
| --- | --- | --- |
| Cache `get`, `put`, `add`, `forget`, `flush`, counters, store choice | S | wrap |
| `Cache.remember!` | S | design |
| Atomic locks | M | wrap |
| `flexible` (stale while revalidate) | M to L | design, roc |
| Storage: read, write, delete, copy, move, URLs, temporary URLs | S | wrap |
| Disk config, S3 (a Cargo feature) | M | wrap, design |
| `storage::fake` | S | wrap |
| HTTP client: `Http.send!` with data, headers, auth, base URL | M | design |
| HTTP client: timeouts, retries | S | wrap, design |
| HTTP client: concurrent requests as one batch effect | M | roc, design |
| HTTP client: streaming, fakes with callbacks | L + M | design |
| Strings: case, slug, plural, substrings, padding (pure Roc) | M | design |
| `Str.random`, `uuid`, `uuid7`, `ulid` | S | wrap |
| Time: formatting, arithmetic, comparison, time zones, parsing | M | design, wrap |
| Time travel in tests: `travel_to`, `freeze_time`, `travel_back` (`Test.travel!` is supported) | S | wrap |
| Lottery and its test controls | S | wrap |
| Feature flags | L (own layer) | identity, macro |
| Search | L (own layer) | identity, macro |

### Console, testing, config, and logging

Supported: commands with a name and a description, `line`, `info`, `warn`, `error`, feature tests with a fresh database for each test, request building, 13 response assertions, the database assertions `has`, `missing`, and `count`, `Test.travel!`, typed env reads, app-owned config sections, the Cors and Database sections, log levels, request spans.

| Gap | Effort | Class |
| --- | --- | --- |
| Command arguments, options, flags | M | design |
| Command aliases, exit codes | S + S | wrap, design |
| More output: tables, `step`, verbosity | S | wrap |
| Prompts: `ask`, `confirm`, `choice` | S (validate M) | wrap, design |
| Progress bars and spinners | M | design |
| Long-running commands | S to M | identity |
| Command tests | M | wrap |
| Value assertions in a test body | S | design |
| Test name filter | S | tooling |
| Parallel tests | L | design |
| Request helpers: `post`, `put`, `delete`, `json`, `form`, `from`, `follow_redirects`, and `acting_as` are supported. `with_session` remains | S | supported (except `with_session`) |
| More response assertions: JSON path, session, cookie, and the other validation assertions (`assert_invalid`, `assert_session_has_input`, `assert_session_missing_input`, `assert_authenticated`, and `assert_guest` are supported) | M | wrap |
| Database assertions: `assert_database_empty`, `assert_model_exists`, `assert_model_missing` (`has`, `missing`, and `count` are supported) | S | wrap |
| Framework config sections: logging, session, cache, mail, server, view | S to M each | wrap |
| Environment tag, `is_local` | S | wrap |
| Boot hook | S | wrap |
| Context: `add`, `get`, `hidden`, `once` | S | wrap |
| Structured log fields as separate keys, log target per module | M + S to M | macro |
| OpenTelemetry (a Cargo feature), custom spans | S + M | tooling, design |
| Service container | not needed | Roc modules and records of functions replace it |

### Tooling and distribution

| Gap | Effort | Class |
| --- | --- | --- |
| A `dev` script: server, queue worker, Vite | S | tooling |
| Watch and restart on save | S to M | tooling |
| `make:*` generators that write Roc | S | tooling |
| Linux target: cross-built `libhost.a` and sysroot | L | tooling |
| Prebuilt host, so that the developer needs no Rust | L | tooling |
| Laravel Cloud | XL | tooling |
| Rust packages and service providers | XL | tooling |

## Corrections and defects

### Claims in the spec or research that are no longer true

- **Spec §27 overstates the identity blocker for middleware.** Middleware on one route or group needs no identity, because `Route::middleware` takes an instance. Only exclusion of an app middleware needs one.
- **The runtime-surface research says all Roc routes share one `HandlerId`.** The host now gives each pool slot its own `roc_route::<SLOT>` type (`host/src/routing.rs:122,269`). The doc-hidden `AuthConfig::__page` can therefore mark a Roc route as an auth page.
- **Validation is not macro-only.** See the Views section.
- **Queues are not a pool problem.** The worker finds a job by name (`job.rs:336`).

### Defects that the analysis found

These cost little to fix. Fix them before you add features that depend on them.

1. **An F64 model field does not compile.** `Row.Cell` and `Row.Kind` have `Double` (`platform/Row.roc:4,9`), but `Values` has no `encode_f64` and `Row.Format` has no F64 parser. `Table.float` can create the column. S.
2. **A response can send one cookie only.** `Response.header` replaces each header with the same name (`platform/Response.roc:43`). A second `Set-Cookie` removes the first. S.
3. **Every Roc listener runs at dispatch** (`host/src/events.rs:36`). The Laravel Rust default runs a listener after commit and drops it on rollback. A Roc listener that sends mail would send it before the commit, and also after a rollback. S.
4. **A nested `DB.transaction!` is an error** (`host/src/context.rs:208`). Laravel Rust supports savepoints. S.
5. **A command cannot return an exit code other than 0 or 1.** S.
6. **The host compiles `redis` and `sqs` but exposes no API for them.** Each Cargo feature makes `libhost.a` larger.

## Delivery order

### Bottlenecks

Agents do not remove these limits. Plan around them.

1. **Design review.** About 25 gaps are "design" items. Each needs a decision under the fidelity rules, and a person must make it. Agents can draft the options. Batch the decisions at the start of each wave, and record each one as an ADR.
2. **Shared files.** Each new hosted effect changes `platform/main.roc` and the generated `host/src/roc_platform_abi.rs`. Many features also change `platform/Application.roc` and the Application check. Parallel agents conflict in these files. Give one integrator the merges, and regenerate the glue after each merge.
3. **The build loop.** A host build uses LTO, and `libhost.a` is 416 MB. Each worktree has its own target directory. The machine's CPU and disk limit the number of agents that can build at the same time.
4. **Roc 0.1.0 compiler traps.** Spec §13 lists the known traps. An agent that hits a new compiler defect works serially until it finds a workaround.
5. **Hidden API.** Queued listeners, `MustVerifyEmail`, and auth pages use doc-hidden `laravel-rust` items. Each one makes an upgrade from `=0.1.6` more expensive. A person must accept each new dependency.

### Waves

Each wave starts with one design session for its decisions. The agents then work in parallel.

| Wave | Content | Depends on |
| --- | --- | --- |
| 0 | Fix the defects. Turn on the cheap Cargo features (`reverb`, `opentelemetry`) | None |
| 1 | The enablers: query chain with update and delete, route middleware, auth guard effects, request body and nested input, binary bodies, job envelope and worker bridge, mail, command arguments, schema basics | Wave 0 |
| 2 | Pagination, validation, redirect and session helpers, policies, notifications, queued listeners, storage, uploads and downloads, cache, HTTP client, processes, schedule extras, test helpers and fakes | Wave 1 |
| 3 | Relations and eager loading, model events, factory extras, MiniJinja views, deferred Inertia props, broadcasting, head metadata, password reset and verification, social login | Waves 1 and 2 |
| 4 | Prototypes and the long tail: workflows, our own feature-flag and search layers, the Linux target and a prebuilt host, parallel tests, tracing | Any wave |

The "real CRUD app" milestone is the end of wave 2. Its acceptance bar is `examples/notes-app`. Status: done in the feature tests. A browser check of the pages is pending. Supported: register, log in, and log out, with the shared `auth.user` prop. Supported: list, create, show, edit, and delete notes, with validation, pagination, and a toast from the page flash. Supported: only the owner views, edits, or deletes a note (`NotePolicy` and `Auth.authorize!`).

### How to run a wave

1. Hold the design session. Record each decision as an ADR in `docs/adr/`.
2. Write one dex task for each gap. Each task names its files, its tests, and its Laravel Rust reference.
3. Give each agent one task in its own worktree.
4. Give the integrator the merges into `main.roc`, the glue regeneration, and the full `test.sh` run.
5. Run the parity tests against a Rust reference app for each new feature.
