# Effects re-enter the Laravel context on the Roc thread

Roc has no async construct, so a hosted effect is a synchronous call, and the Laravel context is a tokio task-local that a blocking thread does not have. The host runs each Roc call on a thread of the tokio blocking pool. Before it enters Roc it captures `Context::current()` and the runtime handle. Each hosted effect runs its async Laravel call with `handle.block_on(context.scope(..))` on that thread. This is the one bridge rule for every subsystem and every kind of entry (request, console command, listener), and `next.run!` follows it too. We chose it because `laravel-rust` documents the `current`/`scope` pair for work that leaves the task, because one rule covers reads, writes, and queries, and because the walking skeleton served 6,000 requests at 64 in parallel with it.

## Considered options

- **Copy before the call.** The host copies what an effect needs into a thread-local. Rejected: it serves reads of known data only. A query or a session write has nothing to copy.
- **Message to the request task.** The effect sends a message and blocks for the answer. Rejected: each effect needs a message type, each entry needs a loop on the request task, and each effect pays two channel hops.
- **Async modelled in Roc.** A handler returns a description of the next step and the host calls back with the result. Rejected: a handler becomes a chain of callbacks, which breaks the one handler type and `?` on effects.

## Consequences

- One request holds one blocking thread while its Roc code runs, as a PHP Laravel request holds one worker. A semaphore bounds the Roc calls in flight to 8 per core (`ROC_MAX_THREADS` sets another bound); more requests wait as futures and hold no thread. The tokio pool limit of 512 was the bound at first, but on one core a 3-second database stall then filled the pool: with musl's malloc the app never recovered, and with mimalloc it failed requests and grew to 1.5 GiB. With 8 threads it failed none. See `bench/chirper/README.md`.
- The host sets mimalloc as the global allocator, so Roc's allocations use it too. musl's malloc has one lock, and on one core 8 Roc threads that contend for it served 364 requests per second at full CPU, where mimalloc served 900 at 35%.
- One request holds one thread at any middleware depth: when the host is already on a Roc thread, it calls the next Roc function inline. The host keeps the captured contexts as a stack on that thread. Without the inline call a request with N app middleware holds N + 1 threads.
- The host wraps each inline entry in `tokio::task::block_in_place`. An entry from inside a transaction body is the same case. Without it the process aborts at the next effect. A run with a real `db::transaction` body proved both.
- The first entry into Roc stays on `spawn_blocking`. Roc and the value conversion add no cost that a load test can see; the thread hop costs 13% to 16% of native throughput on a route with no database call, and one database write hides it. An entry with `block_in_place` on the tokio worker reaches native throughput, but its p99 latency is 3 to 6 times higher, it doubles the threads and the memory, and it panics on a `current_thread` runtime. See `prototype/bridge-cost/README.md`.
- The seeder entry is an exception: it runs inline with `block_in_place` on the seeding task. The framework lets only the task that opened a transaction join it, so a `spawn_blocking` thread cannot write inside the seeding transaction. See `prototype/seeder/README.md`.
- A handler cannot run two effects at the same time. A later hosted effect can take a list of operations and run them together on the host.
- A Roc call cannot be cancelled. After a client disconnects, a started call runs to its end and the host drops the result. A call that still waits for the semaphore never starts.
- A Roc `crash` is not contained. The host reports the message and the route through the Laravel reporter and ends the process. `Try` is the only recoverable path.
- A framework failure inside an effect returns as `Framework(Laravel.Failure)` in the closed `Error` union. `Failure` is opaque and holds a host handle to the original Laravel error, so `?` passes it up and the host renders it as Laravel does.
- `Request` has no setter, so the host continues with the original request after `next.run!(request)`.
- The session hangs off the request and not off the context, so the session effects need the request on the Roc thread.
