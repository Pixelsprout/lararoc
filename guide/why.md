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

This page gives four reasons to write a Laravel-style application in Roc. Each section says what we measured and what we did not measure yet.
<!-- LLM? Signposting: describes the page instead of making the case. Cut it, or open with the main claim. -->

<a name="memory"></a>
## Memory

Roc counts the references to each value. When the count of a value goes to zero, Roc frees the value. Roc has no tracing garbage collector, so a request never waits for a collection pass.
<!-- LLM? Explains reference counting from first principles. Readers know the term: "Roc uses reference counting, not a tracing GC." -->

An application has no `free` calls, no lifetimes, and no borrow checker. A Laravel Rust handler is Rust code, so it must obey the Rust ownership rules. A lararoc handler is a Roc function, and the host releases each Roc value that crosses into Rust.
<!-- LLM? "no X, no Y, and no Z" triad, then two mirrored "A ... handler is" sentences. -->

<a name="performance"></a>
## Performance

lararoc serves requests at about the rate of Laravel Rust. On the one standard workload that we ran, the difference between them was smaller than the difference between two runs of the same app.
<!-- LLM? "serves requests at about the rate of" is stiff. Maybe "is about as fast as Laravel Rust". -->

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
<!-- LLM? Stiff lead-in. Maybe "Caveats:". -->

- Most of the time of each request is the SQLite query. All 10,000 rows match `deleted_at IS NULL`, so SQLite reads and sorts 10,000 index entries for each request. The Rust apps and lararoc use the SQLite C library. Laravel Go uses a translation of SQLite to Go. This workload compares the SQLite drivers more than the frameworks. <!-- LLM? "Most of the time of each request" is an of-chain. -->
- Each server used about 9 of the 10 CPUs, and oha ran on the same machine.
- In its first trial, one Laravel Go request waited 30 seconds and got a 503. Its requests/s for that trial leaves out the 30-second wait. We did not find the cause.
- Do not compare these numbers with the numbers in the post, because the post used a different machine and load tool.

The [bench directory](https://github.com/Pixelsprout/lararoc/tree/main/bench) has the scripts, the fixture generator, the lararoc port, and the raw results of each trial.

The query hides the cost of the move of each request onto a Roc thread. Each Roc call runs on a thread of the tokio blocking pool. The pool has 512 threads by default. When all threads are busy, a request waits in a queue. On a route with no database call, an early prototype load test found that this move cost 13% to 16% of Laravel Rust throughput.
<!-- LLM? "the cost of the move of each request onto a Roc thread" stacks of-phrases. The next three short sentences all have the same beat. -->

<a name="not-measured"></a>
### What we have not measured

- Workload A, the HTML posts listing with a database session. lararoc has no server-side template engine, so the port must build its HTML in Roc or the host must add one.
- A route with no database call on the release host.
- Writes, and the other concurrency levels of the post.

<a name="compile-times"></a>
## Compile times

We timed the [notes app](https://github.com/Pixelsprout/lararoc/tree/main/examples/notes-app), which has 876 lines of Roc. The machine was an Apple silicon Mac with Roc 0.1.0, and each command ran with `--no-cache`:

| Command | Time |
| --- | --- |
| `roc check main.roc` | 0.16 s |
| `roc build --opt=dev main.roc` | 0.52 s |
| `roc build --opt=speed main.roc` | 3.3 s |

`roc main.roc serve` uses the dev backend, so it builds the app in about half a second.

A Laravel Rust app is a Rust crate, so each change is a Rust build. On the same Mac, a debug `cargo build` of the lararoc host takes 8.8 seconds after a change to one file. The host is a Rust crate that depends on Laravel Rust.
<!-- LLM? The last sentence defines the host after the reader needed it. Move it first, or fold it in. -->

<a name="reloading"></a>
### Reloading

lararoc has no hot reload for Roc code yet. `npm run dev` restarts `roc main.roc serve` each time a `.roc` file changes, and the restart builds the app again.

`roc check --watch main.roc` checks the app again each time a source file changes. Vite updates the React pages without a restart, as in a Laravel application.

<a name="pure-functions-and-coding-agents"></a>
## Pure functions and coding agents

Most of a lararoc application is pure data and pure functions:

- A route list is a list of values. <!-- LLM? Says nothing new. Say what being a list of values gets you. -->
- A migration is schema data.
- A model query is a pure chain, and one effect runs it.
- A policy ability is a pure function that returns `Access`. `roc test` checks it with `expect`.

The name of a function that does I/O ends in `!`, and its type uses `=>` in place of `->`. A handler returns a `Try` with the error type `Laravel.Error`, and `Laravel.Error` is a closed union. A reader can see from a type which functions do I/O and which errors they return. A coding agent can see the same thing.
<!-- LLM? "A coding agent can see the same thing." is a punchline kicker. -->

`roc check` rejects a wrong field name, an empty route name, or two routes with the same name. On the notes app the check takes 0.16 seconds, so an agent gets the error before it runs the app. We expect an agent to make fewer wrong edits in code of this shape. We have no measurement of this yet.
<!-- LLM? "code of this shape" is vague. -->

[Effect](https://effect.website) applies the same idea to TypeScript. The type `Effect<A, E, R>` states the success value, the error type, and the services that the effect needs. Roc marks effects and errors in the language, with no library. Roc does not track the services that a function needs.
<!-- LLM? "with no library" is stiff. The last sentence feels tacked on: maybe "Unlike Effect, Roc does not track ...". -->
