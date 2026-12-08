# Benchmark: Laravel's chirps API

This benchmark runs the k6 workloads of Laravel's [framework benchmark](https://github.com/laravel/laravel-framework-benchmarking-2026) (commit `820bd6c`), from the blog post [Laravel Rust benchmark](https://laravel.com/blog/laravel-rust-benchmark). Laravel ran each app on Laravel Cloud. We run the apps on one Mac, in Docker, with the same CPU and memory limits. Do not compare these numbers with the numbers in the post.

The upstream repository has no licence. This directory holds none of its code. `fetch.sh` clones it into `vendor/`, and the scripts read the k6 script and the Laravel Rust app from the clone.

## The API

Each app serves two JSON routes from MySQL 8.4:

| Route | Response |
| --- | --- |
| `GET /api/v1/chirps` | A page of 50 chirps, newest first, each with its author. It uses the paginator JSON of Laravel, with `current_page`, `data`, `next_page_url` and `prev_page_url`. |
| `GET /api/v1/chirps/{id}` | One chirp with its author. A missing id gets 404. |

The database has 10 authors and 200 chirps. All rows have the timestamp `2026-01-01 00:00:00`.

## The apps

| App | Source | Framework | libc |
| --- | --- | --- | --- |
| `laravel-rust` | The upstream `laravel-rust` app, as published | Laravel Rust 0.1.0 | glibc (Debian bookworm) |
| `laravel-rust-pin` | The same app. `fetch.sh` changes its `Cargo.toml` to the Laravel Rust that lararoc pins | Laravel Rust 0.1.6, patched to `Pixelsprout/rust-framework` `f21280a` | glibc (Debian bookworm) |
| `laravel-rust-pin-musl` | The same as `laravel-rust-pin` | The same | musl (Alpine 3.22) |
| `lararoc` | [`apps/lararoc-chirper`](../apps/lararoc-chirper), this repository | lararoc on the same Laravel Rust | musl, static (the `arm64musl` target) |
| `laravel-php` | The upstream `laravel-php` app, as published | Laravel 13.42 with Eloquent, Octane 2.24 on FrankenPHP 1, PHP 8.5 | glibc (Debian bookworm) |

lararoc builds only static musl binaries for Linux. The allocator of musl is slower than the allocator of glibc. `laravel-rust-pin-musl` is the control: it has the same framework and the same libc as `lararoc`.

### The lararoc port

The port has two models, `Chirp` and `Author`, a migration that makes the same tables as the upstream migration, and a seeder that writes the same rows. The handlers are in [`Chirps.roc`](../apps/lararoc-chirper/http/handlers/Chirps.roc).

lararoc has no eager loading. The upstream app calls `with(Chirp::author)` and `load(Chirp::author)`. The port gets the unique `author_id` values of the page with `Paginator.items` and loads the authors with a second query. The apps send the same queries:

| Request | Queries |
| --- | --- |
| Feed page | `count(*)`, the page of chirps with `limit 50 offset n`, and the authors `where id in (...)`. |
| One chirp | The chirp `where id = ?`, and the author `where id in (?)`. |

Laravel Rust selects `chirps.*`. lararoc selects the columns of the model by name. Each response has the same JSON values and the same length as the Laravel Rust response. The order of the keys is different, because Roc sorts the fields of a record by name.

### What the first runs found in the host

The first lararoc ramp served about 425 requests per second, then a 3-second MySQL stall stopped it for the rest of the run. Two faults in the host caused this, and the host fixes both now. The [unbounded results](results/2026-12-08-apple-m5-unbounded) are the runs from before the fixes.

- **No bound on Roc threads.** The host ran each request on its own thread from tokio's blocking pool, which grows to 512 threads. The stall filled it. The host now runs at most 8 Roc threads per core, and `ROC_MAX_THREADS` sets another bound. A request that waits holds no thread, and it never runs if its client has left.
- **musl's malloc.** Roc allocates through the Rust global allocator, which on musl is musl's malloc, with one lock. On one core, 8 Roc threads that contend for that lock served 364 requests per second at full CPU, at a constant 900 requests per second. Laravel Rust does not show this, because on one core tokio runs all of its work on one thread. The host now uses mimalloc, and the same test served all 900 at 35% CPU.

To test the stall alone, [`scripts/pause.sh`](scripts/pause.sh) runs 400 requests per second against one app and pauses MySQL for 3 seconds with `docker pause`. `ROC_MAX_THREADS` sets lararoc's bound for the run:

| App | Failed requests | Threads after the pause |
| --- | ---: | ---: |
| Laravel Rust 0.1.0 | 0 | 4 |
| lararoc, no bound, musl's malloc | 11,499 | 515 |
| lararoc, 512 threads, mimalloc | 1,129 | 515 |
| lararoc, 8 threads, mimalloc | 0 | 14 |

## The setup

Laravel ran each app on its own Laravel Cloud instance. We run every container on one Docker Desktop VM on an Apple M5 Mac with 10 CPUs and 16 GiB of memory. The VM has 10 CPUs and 9.7 GiB of memory.

| Container | Upstream (Laravel Cloud) | Here (Docker limits) |
| --- | --- | --- |
| App | 1 vCPU, 4 GiB | `--cpus=1 --memory=4g` |
| MySQL | MySQL 8.4, 4 GiB, its own cluster | `mysql:8.4`, `--cpus=2 --memory=4g`, a new container for each run |
| Edge | Cloud's edge, with gzip | nginx 1.29 with gzip and `Vary: Accept-Encoding`, `--cpus=2` |
| Load generator | k6 2.3.0 on its own 2 vCPU, 8 GiB instance | `grafana/k6:2.3.0`, `--cpus=2 --memory=8g` |

The k6 script requires gzip responses with `Vary: Accept-Encoding`. Laravel Rust does not compress responses, and Laravel Cloud's edge does it. The [edge container](docker/edge.conf) does the same here, outside the app's CPU limit.

Each app gets the upstream settings for Laravel Rust: `APP_ENV=production`, `APP_DEBUG=false`, `LOG_CHANNEL=stderr`, `LOG_LEVEL=warning` and `DB_MAX_CONNECTIONS=20`. Laravel PHP also gets its own upstream settings: `OCTANE_SERVER=frankenphp`, `OCTANE_WORKERS=4` and `BENCHMARK_CPU_PROFILE=false`.

Laravel Cloud starts Octane itself, and the upstream README does not give that command. The [PHP entrypoint](docker/chirper-php.sh) runs `config:cache` and `route:cache`, as the upstream build command does, and then `php artisan octane:frankenphp` with 4 workers. It uses `php.ini-production` with OPcache. The memory limits are caps, not reservations, so their sum can be more than the VM has.

## The method

`run.sh` runs each app with each profile, one at a time. For each run, it:

1. Starts a new MySQL container.
2. Runs the app's migrations and seed, and checks that the database has 10 authors and 200 chirps.
3. Starts the app and the edge, and waits 10 seconds.
4. Runs the upstream `k6/benchmark.js` with no change, with the flags of the upstream `k6/run.sh`.
5. Samples `docker stats` of each container during the k6 run.
6. Removes all the containers.

The two profiles are those of the post:

| Profile | Load |
| --- | --- |
| `ramp` | 1 to 2,000 requests per second, linear over 20 minutes |
| `steady` | 50 requests per second for 5 minutes |

The request mix is 50% the first feed page, 20% the next page, 10% the previous page, and 20% one chirp. k6 starts 200 VUs and can add up to 1,500. Each request has a 5-second timeout.

`analyze.py` applies the rules in "Read the results" of the upstream README:

- Ramp throughput: the full 10-second window with no HTTP failure and the most successful requests, divided by 10.
- Steady latency: the full 10-second window with the most successful requests. Its p50, p95 and p99 interpolate at position `(n - 1) × p / 100`.
- Peak CPU and memory: the highest `docker stats` value during the k6 run. 100% CPU is one CPU.

## How to run

You need Docker, Roc 0.1.0, Rust with the `aarch64-unknown-linux-musl` target, zig, and Python 3.

1. Build the host for Linux. The script copies it to `platform/targets/arm64musl/libhost.a`:

   ```shell
   ./build.sh
   ./build-musl.sh
   ```

2. Clone the upstream repository:

   ```shell
   bench/chirper/fetch.sh
   ```

3. Build the images. If your network intercepts TLS, set `EXTRA_CA_FILE` to the PEM file of its CA:

   ```shell
   bench/chirper/scripts/build.sh
   ```

4. Run the benchmark. It takes about 140 minutes:

   ```shell
   bench/chirper/scripts/run.sh
   ```

5. Make the tables:

   ```shell
   bench/chirper/scripts/analyze.py bench/chirper/results/<date>-<cpu>
   ```

## Layout

| Path | Contents |
| --- | --- |
| `fetch.sh` | Clones the upstream repository into `vendor/` and makes the pin copy. |
| `docker/` | The Dockerfiles and the edge configuration. |
| `scripts/build.sh` | Builds the five images. |
| `scripts/run.sh` | Runs each app with each profile. |
| `scripts/pause.sh` | Pauses MySQL under load, with the k6 script in `k6/pause.js`. |
| `scripts/analyze.py` | Writes `analysis.json` for each run and `summary.md` for the results directory. |
| `results/` | One directory for each session. Each run directory has the k6 summary, the dashboard report, the stats and the analysis. The raw k6 samples and the copy of the upstream k6 script are not committed. |
