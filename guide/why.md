# Why lararoc?

- [Introduction](#introduction)
- [Memory](#memory)
- [Performance](#performance)
    - [Laravel's framework benchmark](#framework-benchmark)
    - [Workload B: a JSON query](#workload-b)
    - [What we have not measured](#not-measured)
- [Compile times](#compile-times)
    - [Reloading](#reloading)
- [Mistakes caught before the app runs](#application-check)
- [Pure functions and coding agents](#pure-functions-and-coding-agents)

<a name="introduction"></a>
## Introduction

lararoc is about as fast as Laravel Rust, but you write your application in Roc instead of Rust. That means you never manage memory, the app rebuilds in about half a second, and the types show which code does I/O. We have measured some of this but not all of it, and each section below says which is which.

<a name="memory"></a>
## Memory

Roc counts the references to each value and frees the value as soon as the count reaches zero. Because Roc has no tracing garbage collector, a request never waits for a collection pass.

You also never write `free` calls or lifetimes, and there is no borrow checker to satisfy. A Laravel Rust handler is Rust code, so it has to follow Rust's ownership rules. A lararoc handler is a Roc function instead, and when a Roc value crosses into Rust, the [host](installation.md#meet-lararoc) releases it for you.

<a name="performance"></a>
## Performance

lararoc is about as fast as Laravel Rust. On Laravel's own framework benchmark, both serve the full 2,000 requests per second of the ramp with no failed request, and at a steady 50 requests per second lararoc's median latency is 0.26 ms higher than Laravel Rust 0.1.0's.

<a name="framework-benchmark"></a>
### Laravel's framework benchmark

Laravel published the benchmark behind its post [Laravel Rust benchmark](https://laravel.com/blog/laravel-rust-benchmark) as [laravel-framework-benchmarking-2026](https://github.com/laravel/laravel-framework-benchmarking-2026). It is a JSON API for chirps: a feed of 50 chirps per page, each with its author, and one chirp by ID, from MySQL. We ported the API to lararoc and ran Laravel's k6 script unchanged, with its two profiles. The ramp goes from 1 to 2,000 requests per second over 20 minutes, and the steady profile holds 50 requests per second for 5 minutes.

lararoc has no eager loading, so the port loads the authors of a page with a second `where id in (...)` query. Laravel Rust's `with` sends that same query, so lararoc and Laravel Rust send the same queries and return the same JSON values.

Laravel ran each app on Laravel Cloud with 1 vCPU and 4 GiB of memory. We gave each app the same limits in Docker, on an Apple M5 Mac with 10 CPUs and 16 GB of memory, with MySQL 8.4, an nginx container for the gzip that Laravel Cloud's edge adds, and k6 2.3.0. The apps are:

- **Laravel PHP**, Laravel's app on Octane with FrankenPHP and 4 workers.
- **Laravel Rust 0.1.0**, Laravel's app as published.
- **Laravel Rust 0.1.6 on musl**, the same app on the version lararoc used for this benchmark. lararoc builds only static musl binaries for Linux, so this app shows how much of the difference comes from musl and how much from lararoc.
- **lararoc**, the port.

The ramp result is the best 10-second window with no failed request, as Laravel's README defines it:

| App | Requests/s | p50 | p95 | p99 | Peak CPU | Peak memory |
| --- | ---: | ---: | ---: | ---: | ---: | ---: |
| lararoc | 1,991 | 0.59 ms | 1.62 ms | 8.02 ms | 71% | 74 MiB |
| Laravel Rust 0.1.6 on musl | 1,992 | 0.59 ms | 1.53 ms | 5.38 ms | 43% | 18 MiB |
| Laravel Rust 0.1.0 | 1,990 | 0.57 ms | 1.89 ms | 13.12 ms | 71% | 29 MiB |
| Laravel PHP | 227 | 1,967 ms | 2,348 ms | 2,388 ms | 106% | 292 MiB |

At a steady 50 requests per second, the best 10-second window gave:

| App | p50 | p95 | p99 | Peak CPU | Peak memory |
| --- | ---: | ---: | ---: | ---: | ---: |
| lararoc | 2.99 ms | 4.36 ms | 5.32 ms | 8.4% | 49.5 MiB |
| Laravel Rust 0.1.6 on musl | 2.70 ms | 4.35 ms | 4.82 ms | 6.5% | 6.9 MiB |
| Laravel Rust 0.1.0 | 2.73 ms | 4.50 ms | 5.60 ms | 6.3% | 7.9 MiB |
| Laravel PHP | 7.44 ms | 11.71 ms | 13.13 ms | 35% | 111.9 MiB |

Read the numbers with these limits:

- The ramp stops at 2,000 requests per second, and lararoc and both Laravel Rust apps reach it, so it doesn't show which of them would fail first. At the top of the ramp lararoc used 71% of its CPU, against 43% for Laravel Rust 0.1.6 on musl.
- lararoc uses more memory, mostly because of mimalloc. Before the host switched to it, lararoc's steady run peaked at 10.1 MiB.
- Laravel PHP's latencies in the ramp are about 2 seconds, because its 4 workers were already saturated in its best window and requests queued.
- Laravel Cloud starts Octane itself, and Laravel's repository doesn't give the command, so we started it with 4 workers.
- Every container ran in one Docker VM on one Mac. Each app had its own CPU limit, but MySQL, nginx and k6 shared the VM. So do not compare these numbers with the numbers in Laravel's post.
- Each profile ran once per app.

The first run of this benchmark found two faults in the lararoc host. It ran every request on its own thread, so after a 3-second MySQL stall it had hundreds of Roc threads at once, and they all contended for musl's malloc, which has one lock. lararoc never caught up and failed every request for the rest of the ramp. The host now runs at most 8 Roc threads per core and uses mimalloc. The [chirper benchmark directory](https://github.com/Pixelsprout/lararoc/tree/main/bench/chirper) has the port, the scripts, the raw results of both runs, and a test that pauses MySQL under load.

<a name="workload-b"></a>
### Workload B: a JSON query

This benchmark follows the method of Punyapal Shah ([@MrPunyapal](https://github.com/MrPunyapal)) in [Laravel PHP vs Laravel Go vs Laravel Rust](https://mrpunyapal.dev/blog/laravel-php-go-rust-benchmark). The Laravel Rust and Laravel Go apps are his [basic-crud-rust](https://github.com/MrPunyapal/basic-crud-rust) and [basic-crud-go](https://github.com/MrPunyapal/basic-crud-go). We added his workload B route to each app, ported it to lararoc, and wrote a 10,000-post fixture from the description in his post.

Workload B is one JSON route with no session. It returns the IDs and titles of the 10 posts with the highest IDs from a SQLite database with WAL on:

```sql
SELECT id, title FROM posts WHERE deleted_at IS NULL ORDER BY id DESC LIMIT 10;
```

Each app returned the same 442 bytes. The machine was an Apple M5 Mac with 10 CPUs and 16 GB of memory. The load tool was [oha](https://github.com/hatoo/oha) 1.17.0, with 10 concurrent clients and two 20-second trials over loopback. The second trial ran the apps in the reverse order. Each latency is the median of the two trials:

| App | p50 | p95 | p99 | Requests/s | Peak memory |
| --- | ---: | ---: | ---: | ---: | ---: |
| lararoc | 1.36 ms | 2.19 ms | 2.58 ms | 6,687–6,780 | 41.1 MiB |
| Laravel Rust 0.1.6, the version lararoc used for this benchmark | 1.37 ms | 2.15 ms | 2.47 ms | 6,639–6,884 | 43.0 MiB |
| Laravel Rust 0.1.2, as basic-crud-rust pins it | 1.36 ms | 2.16 ms | 2.53 ms | 6,674–6,868 | 47.7 MiB |
| Laravel Go 0.1.0 | 3.44 ms | 5.18 ms | 5.87 ms | 2,530–2,679 | 49.8 MiB |

Read the numbers with these limits:

- The SQLite query takes most of each request's time. All 10,000 rows match `deleted_at IS NULL`, so SQLite reads and sorts 10,000 index entries on every request. The Rust apps and lararoc use the SQLite C library, while Laravel Go uses a translation of SQLite to Go. So this workload compares the SQLite drivers more than the frameworks.
- Each server used about 9 of the 10 CPUs, and oha ran on the same machine.
- In its first trial, one Laravel Go request waited 30 seconds and got a 503. Its requests/s for that trial leaves out the 30-second wait. We did not find the cause.
- Do not compare these numbers with the numbers in the post, because the post used a different machine and load tool.
- We ran workload B before the host bounded its Roc threads and switched to mimalloc.

The [bench directory](https://github.com/Pixelsprout/lararoc/tree/main/bench) has the scripts, the fixture generator, the lararoc port, and the raw results of each trial.

Because the query dominates, it also hides the time spent moving each request onto a Roc thread. Every Roc call runs on a thread from tokio's blocking pool, at most 8 per core at once, and the other requests wait without holding a thread. On a route with no database call, an early prototype load test found that this hop took 13% to 16% off Laravel Rust's throughput.

<a name="not-measured"></a>
### What we have not measured

- Workload A, the HTML posts listing with a database session. lararoc has no server-side template engine, so the port must build its HTML in Roc or the host must add one.
- A route with no database call on the release host.
- Load above 2,000 requests per second, which would show whether lararoc or Laravel Rust fails first.
- Writes, and the other concurrency levels of the post.

<a name="compile-times"></a>
## Compile times

We timed the [notes app](https://github.com/Pixelsprout/lararoc/tree/main/examples/notes-app), which has 876 lines of Roc, on an Apple silicon Mac with Roc 0.1.0. Each command ran with `--no-cache`:

| Command | Time |
| --- | --- |
| `roc check main.roc` | 0.16 s |
| `roc build --opt=dev main.roc` | 0.52 s |
| `roc build --opt=speed main.roc` | 3.3 s |

`roc main.roc serve` uses the dev backend, so it builds the app in about half a second.

A Laravel Rust app is a Rust crate, so every change means a Rust build. For scale, the lararoc host is also a Rust crate that depends on Laravel Rust, and a debug `cargo build` of it takes 8.8 seconds on the same Mac after a change to one file.

<a name="reloading"></a>
### Reloading

`roc main.roc serve` reloads your Roc code in place when you save a file, so the server keeps running and the host is never rebuilt. If the new code has a type error, the server prints the errors and keeps the old code. The host reads `.env` only when it starts, so `roc run lararoc dev` restarts the server when `.env` changes.

While you work, `roc check --watch main.roc` checks the app again on every change to a source file. Vite updates the React pages without a restart too.

<a name="application-check"></a>
## Mistakes caught before the app runs

`roc check main.roc` also runs the platform's [application check](structure.md#the-application-check) over the `Application` record, so a mistake in the routes, commands, or migrations fails the check instead of a request. The check needs no database and no `.env`, and `roc check --watch` runs it every time you save.

Laravel Rust and Laravel Go find most of these mistakes too, such as two routes with the same method and URI, but only when the app starts. Two mistakes they find only when a request hits them, and `roc check` finds both:

- An `api` route with `Authenticate` or `RedirectIfAuthenticated`. Both middleware read the session, which `api` routes don't have, so Laravel Rust and Laravel Go answer every request to that route with a 500.
- A route named `login`, `dashboard`, or `home` that doesn't accept `GET`. The auth middleware redirects visitors to these routes, so in Laravel Rust and Laravel Go the redirect ends in a 405.

The check misses one thing that Laravel Rust catches. A route name in `Url.route!` or `Redirect.route` is a string, so a wrong one fails only when the handler runs. Laravel Rust names a route by its handler function instead, so a wrong name there is a compile error.

<a name="pure-functions-and-coding-agents"></a>
## Pure functions and coding agents

Most of a lararoc application is pure data and pure functions:

- A route list is a list of values, so `roc check` can see every route and reject a duplicate name before the app runs.
- A migration is schema data.
- A model query is a pure chain, and one effect runs it.
- A policy ability is a pure function that returns `Access`. `roc test` checks it with `expect`.

A function that does I/O has a name that ends in `!`, and its type uses `=>` instead of `->`. A handler returns a `Try` whose error type is `Laravel.Error`, a closed union. So the types alone tell you, or a coding agent reading the code, which functions do I/O and which errors they can return.

`roc check` rejects a wrong field name, an empty route name, or two routes with the same name, and on the notes app it finishes in 0.16 seconds. An agent therefore sees the error before it ever runs the app. We expect agents to make fewer wrong edits when effects and errors are in the types, but we have not measured that yet.

[Effect](https://effect.website) brings the same idea to TypeScript as a library: the type `Effect<A, E, R>` states the success value, the error type, and the services that the effect needs. Roc builds effects and errors into the language itself. Unlike Effect, though, Roc does not track which services a function needs.
