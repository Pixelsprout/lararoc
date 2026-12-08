# Benchmark: workload B

This benchmark follows the method of Punyapal Shah ([@MrPunyapal](https://github.com/MrPunyapal)) in [Laravel PHP vs Laravel Go vs Laravel Rust](https://mrpunyapal.dev/blog/laravel-php-go-rust-benchmark). The Laravel Rust and Laravel Go apps are his [basic-crud-rust](https://github.com/MrPunyapal/basic-crud-rust) (MIT) and [basic-crud-go](https://github.com/MrPunyapal/basic-crud-go). We added one JSON route to each app, and we wrote a 10,000-post fixture from the description in his post. Our machine and load tool are different, so do not compare these numbers with his.

This directory runs workload B of the post only: a JSON route that returns the 10 newest posts. Workload A, the HTML posts listing, is not here yet. The [performance section of the guide](../guide/why.md#not-measured) lists what we have not measured yet.

The [`chirper`](chirper) directory runs a second benchmark: the chirps API and k6 workloads of Laravel's own framework benchmark.

## The apps

| App | Source | Change for the benchmark | Port |
| --- | --- | --- | --- |
| `basic-crud-rust` | basic-crud-rust at `4cf225a`, Laravel Rust 0.1.2 as published | [`patches/basic-crud-rust-bench-route.patch`](apps/patches/basic-crud-rust-bench-route.patch) | 8801 |
| `basic-crud-rust-pin` | The same commit and patch, on the Laravel Rust that lararoc pins (0.1.6, patched to `Pixelsprout/rust-framework` `f21280a`) | [`patches/basic-crud-rust-lararoc-pin.patch`](apps/patches/basic-crud-rust-lararoc-pin.patch) changes only `Cargo.toml` and `Cargo.lock` | 8804 |
| `basic-crud-go` | basic-crud-go at `3380d74`, go.laravel.com v0.1.0 | [`go-bench/main.go`](apps/go-bench/main.go), our own file | 8802 |
| `lararoc-crud` | [`apps/lararoc-crud`](apps/lararoc-crud), this repository | The app has only this route and `/up` | 8803 |

Each app answers `GET /api/bench/posts`. Each app runs one query:

```sql
SELECT id, title FROM posts WHERE deleted_at IS NULL ORDER BY id DESC LIMIT 10;
```

The Rust and Go apps send this SQL text. lararoc has no raw SQL, so its model query chain builds `select "id", "title" from "posts" where "deleted_at" is null order by "id" desc limit ?`. Each app returns the same 442-byte JSON body: `[{"id":10000,"title":"Benchmark post #10000"},...]`. The route is in the `api` group of each app, so it has no session and no authentication.

The post measured basic-crud-go at `721260f`. We use `3380d74`, the head of the repository. It adds the `(deleted_at, title)` index and the narrow listing projection that the post describes. The benchmark route does not use either.

basic-crud-go has no licence. This repository holds none of its code and no patch of its files. `apps/fetch.sh` clones it and copies `go-bench/main.go` to `cmd/bench/main.go` in the clone. That file is a second `main` package. It calls the app's own `bootstrap.Options()` and adds the route to the API routes. No file of the app changes.

The patches change basic-crud-rust, which has the MIT licence. [`patches/LICENSE-basic-crud-rust.md`](apps/patches/LICENSE-basic-crud-rust.md) is its licence notice.

## The fixture

The post gives the fixture but no generator. [`fixture/make_fixture.py`](fixture/make_fixture.py) writes one that is the same each time:

- 10 categories, with the names from the basic-crud-rust seeder.
- 10,000 posts. Each post has 1,584 bytes of rich text content.
- 80% of the posts are published, and 10% are featured. No post is deleted.
- The last post has a 320x180 PNG. Workload B does not read the image.
- The titles are `Benchmark post #00001` and up. We chose this length so the response is 442 bytes, the same size as in the post.

[`fixture/build.sh`](fixture/build.sh) runs the basic-crud-rust migrations on a new file, so the schema has the app's composite indexes. Then it adds the rows and sets `PRAGMA journal_mode=WAL`. The WAL mode stays in the file. The apps run no migrations against the benchmark database.

## The method

1. Build all the apps and the fixture first. Never run a trial while a build runs.
2. Check that the response bodies of all the apps have the same SHA-256. If they differ, `run.sh` stops before the load test.
3. Run one app at a time on one machine, over loopback.
4. Before each run, wait until the machine is quiet. `run.sh` waits until the summed `%CPU` of all processes is below `QUIET_CPU` (default 100, one core).
5. Copy the fixture to a new file, and start the app on that copy.
6. Warm up the app with `oha -z 5s -c 10`.
7. Measure with `oha -z 20s -c 10 -w --no-tui --output-format json`.
8. Sample the RSS and the CPU time of the server process every 200 ms with `ps -o rss=,time=`.
9. Stop the server.
10. Run trial 2 in the reverse app order.

Each app gets the same environment: `APP_ENV=production`, `APP_DEBUG=false`, `LOG_LEVEL=info` to stderr, and `SESSION_DRIVER=database`. The route does not use the session. `-w` makes oha wait for the requests in flight at the deadline, so that oha does not count them as errors.

The load tool is [oha](https://github.com/hatoo/oha). The post used a Node.js client. Each build uses the release profile of its own project. basic-crud-rust uses mimalloc and no LTO. The lararoc host uses LTO and the system allocator. The lararoc app is built with `roc build main.roc --output=app`, which uses LLVM with `--opt=speed`.

## How to run

You need Rust (rustup), Go 1.26 or later with `GOTOOLCHAIN=auto` (the Go app asks for Go 1.27), Roc 0.1.0, oha, Python 3, and sqlite3.

1. Build the apps and the fixture:

   ```shell
   bench/scripts/build.sh
   ```

2. Close other programs. Do not run a build during the trials.
3. Run the parity check and the trials:

   ```shell
   bench/scripts/run.sh
   ```

`run.sh` writes `bench/results/<date>-<cpu>/`:

| Path | Contents |
| --- | --- |
| `env.txt` | The machine, the tool versions, the commits, and the checksums. |
| `parity/` | The body and headers of each app, and `sha256.txt`. |
| `oha/` | The oha JSON of each measured run. |
| `samples/` | The RSS and CPU samples, and the start and end times of each run. |
| `logs/` | The server output, and the busiest processes before each run. |
| `summary.md` | The tables. `scripts/summarize.py` makes it again from the files above. |
| `notes.md` | Optional notes on the run, written by hand. `summarize.py` adds them to `summary.md`. |

## Layout

| Path | Contents |
| --- | --- |
| `apps/fetch.sh` | Clones the two apps into `apps/vendor/` and adds the route. |
| `apps/patches/` | The basic-crud-rust patches and its licence. |
| `apps/go-bench/` | Our `main` package for basic-crud-go. |
| `apps/lararoc-crud/` | The lararoc app. |
| `fixture/` | The fixture generator and its build script. |
| `scripts/` | `build.sh`, `run.sh`, `sample.sh`, `env.sh`, and `summarize.py`. |
| `results/` | One directory for each run. |
