# Why lararoc?

- [Introduction](#introduction)
- [Memory](#memory)
- [Performance](#performance)
    - [Workload B: a JSON query](#workload-b)
    - [What we have not measured](#not-measured)
- [Compile times](#compile-times)
    - [Reloading](#reloading)
- [Pure functions and coding agents](#pure-functions-and-coding-agents)

<a name="introduction"></a>
## Introduction

lararoc is about as fast as Laravel Rust, but you write your application in Roc instead of Rust. That means you never manage memory, the app rebuilds in about half a second, and the types show which code does I/O. We have measured some of this but not all of it, and each section below says which is which.

<a name="memory"></a>
## Memory

Roc counts the references to each value and frees the value as soon as the count reaches zero. Because Roc has no tracing garbage collector, a request never waits for a collection pass.

You also never write `free` calls or lifetimes, and there is no borrow checker to satisfy. A Laravel Rust handler is Rust code, so it has to follow Rust's ownership rules. A lararoc handler is a Roc function instead, and when a Roc value crosses into Rust, the host releases it for you.

<a name="performance"></a>
## Performance

lararoc is about as fast as Laravel Rust. On the one standard workload we have run, the gap between them was smaller than the gap between two runs of the same app.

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
| Laravel Rust 0.1.6, the version that lararoc pins | 1.37 ms | 2.15 ms | 2.47 ms | 6,639–6,884 | 43.0 MiB |
| Laravel Rust 0.1.2, as basic-crud-rust pins it | 1.36 ms | 2.16 ms | 2.53 ms | 6,674–6,868 | 47.7 MiB |
| Laravel Go 0.1.0 | 3.44 ms | 5.18 ms | 5.87 ms | 2,530–2,679 | 49.8 MiB |

Read the numbers with these limits:

- The SQLite query takes most of each request's time. All 10,000 rows match `deleted_at IS NULL`, so SQLite reads and sorts 10,000 index entries on every request. The Rust apps and lararoc use the SQLite C library, while Laravel Go uses a translation of SQLite to Go. So this workload compares the SQLite drivers more than the frameworks.
- Each server used about 9 of the 10 CPUs, and oha ran on the same machine.
- In its first trial, one Laravel Go request waited 30 seconds and got a 503. Its requests/s for that trial leaves out the 30-second wait. We did not find the cause.
- Do not compare these numbers with the numbers in the post, because the post used a different machine and load tool.

The [bench directory](https://github.com/Pixelsprout/lararoc/tree/main/bench) has the scripts, the fixture generator, the lararoc port, and the raw results of each trial.

Because the query dominates, it also hides the time spent moving each request onto a Roc thread. Every Roc call runs on a thread from tokio's blocking pool, which has 512 threads by default. When they are all busy, requests wait in a queue. On a route with no database call, an early prototype load test found that this hop took 13% to 16% off Laravel Rust's throughput.

<a name="not-measured"></a>
### What we have not measured

- Workload A, the HTML posts listing with a database session. lararoc has no server-side template engine, so the port must build its HTML in Roc or the host must add one.
- A route with no database call on the release host.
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

lararoc has no hot reload for Roc code yet. Instead, `npm run dev` restarts `roc main.roc serve` whenever a `.roc` file changes, and the restart rebuilds the app.

While you work, `roc check --watch main.roc` checks the app again on every change to a source file. Vite still updates the React pages without a restart, just as it does in a Laravel application.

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
