# Why lararoc?

- [Introduction](#introduction)
- [Memory](#memory)
- [Performance](#performance)
    - [The benchmark plan](#the-benchmark-plan)
- [Compile times](#compile-times)
    - [Reloading](#reloading)
- [Pure functions and coding agents](#pure-functions-and-coding-agents)

<a name="introduction"></a>
## Introduction

This page gives four reasons to write a Laravel-style application in Roc. Each section says what we measured and what we did not measure yet.

<a name="memory"></a>
## Memory

Roc counts the references to each value. When the count of a value goes to zero, Roc frees the value. Roc has no tracing garbage collector, so a request never waits for a collection pass.

An application has no `free` calls, no lifetimes, and no borrow checker. A Laravel Rust handler is Rust code, so it must obey the Rust ownership rules. A lararoc handler is a Roc function, and the host releases each Roc value that crosses into Rust.

<a name="performance"></a>
## Performance

We expect lararoc to serve requests at a rate near Laravel Rust. We have not tested this with a standard benchmark yet.

The evidence so far is one prototype load test, in [decision record 0005](https://github.com/Pixelsprout/lararoc/blob/main/docs/adr/0005-effects-re-enter-the-laravel-context.md). In that test, the Roc code and the value conversion added no cost that the load test could see. The move of each request onto a Roc thread cost 13% to 16% of Laravel Rust throughput on a route with no database call. A route with one database write hid that cost.

Each Roc call runs on a thread of the tokio blocking pool. The pool has 512 threads by default. When all threads are busy, a request waits in a queue.

<a name="the-benchmark-plan"></a>
### The benchmark plan

Punyapal Shah [compared Laravel PHP, Laravel Go, and Laravel Rust](https://mrpunyapal.dev/blog/laravel-php-go-rust-benchmark) with one CRUD app for each. The Laravel Rust app is [basic-crud-rust](https://github.com/MrPunyapal/basic-crud-rust). His runs used SQLite with WAL on, database sessions, and a fixture of 10,000 posts. The repository seeds 60 posts and does not include the fixture generator, so we will build the fixture from the description in the post. We will compare lararoc with that app:

1. Port the routes of workloads A and B of `basic-crud-rust` to lararoc. Keep the queries, the session driver, and the fixture.
2. Build `basic-crud-rust` against the Laravel Rust version that the lararoc release pins.
3. Build `basic-crud-rust` with `cargo build --release`.
4. Build the port with `roc build main.roc --output=app`. This command uses the LLVM backend, `--opt=speed`.
5. Run one app at a time on one machine, over loopback.
6. Run workload A, the HTML posts listing. Use 10 concurrent clients and two 60-second trials. Reverse the app order in the second trial.
7. Run workload B, a JSON route with no session that returns the IDs and titles of the 10 posts with the highest IDs. Add the same route to `basic-crud-rust`. Use 10 concurrent clients and two 20-second trials.
8. Record the p50, p95, and p99 latency, the requests per second, the error rate, and the memory and CPU use of each app.

The post used its own Node.js load client, which it does not publish. Use one load tool for both apps, and name it with the results. Do not compare our numbers with the numbers in the post, because the post used a different machine.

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

<a name="reloading"></a>
### Reloading

lararoc has no hot reload for Roc code yet. `npm run dev` restarts `roc main.roc serve` each time a `.roc` file changes, and the restart builds the app again.

`roc check --watch main.roc` checks the app again each time a source file changes. Vite updates the React pages without a restart, as in a Laravel application.

<a name="pure-functions-and-coding-agents"></a>
## Pure functions and coding agents

Most of a lararoc application is pure data and pure functions:

- A route list is a list of values.
- A migration is schema data.
- A model query is a pure chain, and one effect runs it.
- A policy ability is a pure function that returns `Access`. `roc test` checks it with `expect`.

The name of a function that does I/O ends in `!`, and its type uses `=>` in place of `->`. A handler returns a `Try` with the error type `Laravel.Error`, and `Laravel.Error` is a closed union. A reader can see from a type which functions do I/O and which errors they return. A coding agent can see the same thing.

`roc check` rejects a wrong field name, an empty route name, or two routes with the same name. On the notes app the check takes 0.16 seconds, so an agent gets the error before it runs the app. We expect an agent to make fewer wrong edits in code of this shape. We have no measurement of this yet.

[Effect](https://effect.website) applies the same idea to TypeScript. The type `Effect<A, E, R>` states the success value, the error type, and the services that the effect needs. Roc marks effects and errors in the language, with no library. Roc does not track the services that a function needs.
