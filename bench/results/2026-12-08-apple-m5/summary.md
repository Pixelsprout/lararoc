# Workload B: the 10 newest posts as JSON

This benchmark follows the method of Punyapal Shah ([@MrPunyapal](https://github.com/MrPunyapal)) in
[Laravel PHP vs Laravel Go vs Laravel Rust](https://mrpunyapal.dev/blog/laravel-php-go-rust-benchmark).
The Laravel Rust and Laravel Go apps are his [basic-crud-rust](https://github.com/MrPunyapal/basic-crud-rust) (MIT)
and [basic-crud-go](https://github.com/MrPunyapal/basic-crud-go). We added one JSON route to each, and we wrote a
10,000-post fixture from the description in his post. Our machine and load tool are different, so do not compare
these numbers with his.

Each app ran one query against a copy of the same 10,000-post SQLite database (WAL on):

```sql
SELECT id, title FROM posts WHERE deleted_at IS NULL ORDER BY id DESC LIMIT 10;
```

All 4 bodies were 442 bytes with the SHA-256 `94993621a620da2ceaa50cdf43f1ed9597a531fa879202ce46a8c5a1929644fc`.
Each trial ran `oha -z 20s -c 10 -w` over loopback after a 5s warm-up.
Trial 2 ran the apps in the reverse order. See `env.txt` for the machine and the versions.

## Median of the two trials

Each latency is the median of the two trial percentiles. Requests/sec is the range of the two trials.

| App | p50 | p95 | p99 | Requests/sec | Error rate | Peak RSS | CPU s per trial | CPU ms per request |
| --- | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: |
| Laravel Rust 0.1.2 (basic-crud-rust) | 1.36 ms | 2.16 ms | 2.53 ms | 6,673.8-6,868.0 | 0.000% | 47.7 MiB | 175.75 | 1.30 |
| Laravel Rust 0.1.6+f21280a (basic-crud-rust) | 1.37 ms | 2.15 ms | 2.47 ms | 6,639.4-6,883.5 | 0.000% | 43.0 MiB | 177.39 | 1.31 |
| Laravel Go (basic-crud-go) | 3.44 ms | 5.18 ms | 5.87 ms | 1,510.9-2,678.8 | 0.001% | 49.8 MiB | 179.84 | 3.45 |
| lararoc (lararoc-crud) | 1.36 ms | 2.19 ms | 2.58 ms | 6,687.3-6,780.2 | 0.000% | 41.1 MiB | 176.46 | 1.31 |

## Each trial

| Trial | App | p50 | p95 | p99 | Requests/sec | Requests | Not 200 | oha s | Idle RSS | Peak RSS | CPU s | CPU ms per request |
| --- | --- | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: |
| 1 | Laravel Rust 0.1.2 (basic-crud-rust) | 1.39 ms | 2.16 ms | 2.52 ms | 6,673.8 | 133,505 | 0 | 20.0 | 24.6 MiB | 46.9 MiB | 176.48 | 1.32 |
| 1 | Laravel Rust 0.1.6+f21280a (basic-crud-rust) | 1.40 ms | 2.15 ms | 2.50 ms | 6,639.4 | 132,811 | 0 | 20.0 | 24.3 MiB | 43.0 MiB | 177.76 | 1.34 |
| 1 | Laravel Go (basic-crud-go) | 3.39 ms | 5.08 ms | 5.62 ms | 1,510.9 | 50,600 | 1 | 33.5 | 28.1 MiB | 49.6 MiB | 176.99 | 3.50 |
| 1 | lararoc (lararoc-crud) | 1.34 ms | 2.20 ms | 2.69 ms | 6,780.2 | 135,632 | 0 | 20.0 | 19.5 MiB | 41.1 MiB | 175.49 | 1.29 |
| 2 | lararoc (lararoc-crud) | 1.39 ms | 2.19 ms | 2.46 ms | 6,687.3 | 133,774 | 0 | 20.0 | 19.5 MiB | 41.0 MiB | 177.43 | 1.33 |
| 2 | Laravel Go (basic-crud-go) | 3.49 ms | 5.28 ms | 6.12 ms | 2,678.8 | 53,588 | 0 | 20.0 | 28.4 MiB | 49.8 MiB | 182.69 | 3.41 |
| 2 | Laravel Rust 0.1.6+f21280a (basic-crud-rust) | 1.35 ms | 2.14 ms | 2.45 ms | 6,883.5 | 137,691 | 0 | 20.0 | 24.2 MiB | 42.2 MiB | 177.02 | 1.29 |
| 2 | Laravel Rust 0.1.2 (basic-crud-rust) | 1.34 ms | 2.16 ms | 2.54 ms | 6,868.0 | 137,376 | 0 | 20.0 | 24.6 MiB | 47.7 MiB | 175.03 | 1.27 |

Not 200 counts the responses with another status and the requests that failed. oha s is the time from
the first request to the last answer. Requests/sec is the requests divided by oha s. `-w` makes oha wait
for the requests in flight at the deadline, so one slow request makes oha s longer than the run.

Idle RSS is the largest sample in the second before the warm-up. Peak RSS covers the whole run, warm-up
included. CPU s is the user and system CPU time of the server process during the measured
run, from `ps` samples every 200 ms. Each server is one process. oha ran on the same machine.

## Notes on this run

- In trial 1, one request to Laravel Go waited 30 seconds. Laravel Go then answered 503 and logged `GET /api/bench/posts took longer than 30s to answer`. oha waited for that request (`-w`), so its run took 33.5 s, and its requests/sec for that trial (1,510.9) divides by 33.5 s. The other 50,599 requests finished in the 20 seconds, about 2,530 per second. We did not find the cause. Trial 2 had no slow request.
- Each server used about 8.8 of the 10 CPUs during each run, and oha ran on the same CPUs. The CPU time of each request is close to its p50 latency, also with 1 client.
- Most of that CPU time is the SQLite query. SQLite runs the query with the covering index `posts_deleted_at_title_index` (deleted_at=?). All 10,000 rows match `deleted_at IS NULL`, so SQLite reads 10,000 index entries and sorts them by `id` in a temporary B-tree. The schema comes from the basic-crud-rust migrations, and nobody ran `ANALYZE`.
- The two Laravel Rust builds and lararoc use the SQLite C library through sqlx. Laravel Go uses modernc.org/sqlite, a translation of SQLite to Go. The query cost dominates, so this workload compares the SQLite drivers more than the frameworks.
