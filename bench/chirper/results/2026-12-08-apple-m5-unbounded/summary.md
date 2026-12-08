# Results

```text
date: 2026-12-08T03:14:56Z
machine: Apple M5, 10 cpus, 16 GiB
docker: 29.5.3, 10 cpus, 10418655232 bytes, linux/aarch64
upstream: 820bd6cde24f4b7cd7d0956874f724309ea0cb3e
lararoc: 155d8c41a2d43696e6ef72d71e88cd3332f41288 with uncommitted changes
image lararoc: sha256:06453ba2e38820fe1a2ecfecc63f1f7ffadd3dd879bd0fdeba0492a42366b948
image laravel-rust: sha256:9474175ae17f9f319273e85247be37faaf50a81684b3653b6d5a5e5285df9cc4
image laravel-rust-pin: sha256:95de458e2753a3e6eb6245413b6ebc982c3ab48bbdeb320aa4b2c5ba5f40c0eb
image laravel-rust-pin-musl: sha256:a2722dc8b319aab3373e94cf7b00db3b7bdfd386ae4a0d70bd191ce64a4a6591
date: 2026-12-08T04:02:22Z
machine: Apple M5, 10 cpus, 16 GiB
docker: 29.5.3, 10 cpus, 10418655232 bytes, linux/aarch64
upstream: 820bd6cde24f4b7cd7d0956874f724309ea0cb3e
lararoc: 155d8c41a2d43696e6ef72d71e88cd3332f41288 with uncommitted changes
image laravel-rust-pin-musl: sha256:a2722dc8b319aab3373e94cf7b00db3b7bdfd386ae4a0d70bd191ce64a4a6591
image laravel-php: sha256:329740699d2d30408912ffeec4451d2768ff5b6862cad6668d1c3e1614c75bb0
date: 2026-12-08T04:43:08Z
machine: Apple M5, 10 cpus, 16 GiB
docker: 29.5.3, 10 cpus, 10418655232 bytes, linux/aarch64
upstream: 820bd6cde24f4b7cd7d0956874f724309ea0cb3e
lararoc: 155d8c41a2d43696e6ef72d71e88cd3332f41288 with uncommitted changes
image lararoc: sha256:06453ba2e38820fe1a2ecfecc63f1f7ffadd3dd879bd0fdeba0492a42366b948
image laravel-rust: sha256:9474175ae17f9f319273e85247be37faaf50a81684b3653b6d5a5e5285df9cc4
image laravel-rust-pin-musl: sha256:a2722dc8b319aab3373e94cf7b00db3b7bdfd386ae4a0d70bd191ce64a4a6591
image laravel-php: sha256:329740699d2d30408912ffeec4451d2768ff5b6862cad6668d1c3e1614c75bb0
```

## Ramp: 1 to 2,000 requests per second over 20 minutes

| App | Peak RPS (best clean 10 s window) | p50 ms | p95 ms | p99 ms | Window drops | HTTP failures (run) | Dropped (run) | Peak app CPU | Peak app memory |
| --- | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: |
| lararoc | 424.3 | 1.03 | 2.71 | 4.77 | 0 | 278,766 | 862,413 | 167.3% | 2,944.0 MiB |

## Steady: 50 requests per second for 5 minutes

| App | RPS (best 10 s window) | p50 ms | p95 ms | p99 ms | HTTP failures (run) | Peak app CPU | Peak app memory |
| --- | ---: | ---: | ---: | ---: | ---: | ---: | ---: |
| lararoc | 50.1 | 3.62 | 6.11 | 7.89 | 0 | 12.6% | 10.6 MiB |

## Other containers (peak CPU, peak memory)

| Run | MySQL | Edge | k6 |
| --- | ---: | ---: | ---: |
| lararoc-ramp | 49.3%, 514 MiB | 77.0%, 50 MiB | 258.4%, 733 MiB |
| lararoc-steady | 4.5%, 473 MiB | 2.3%, 18 MiB | 14.7%, 111 MiB |

## Notes

These are the first lararoc runs. The host ran each request on its own thread from tokio's blocking pool, with no bound, and used musl's malloc. Both are fixed now. The results in `../2026-12-08-apple-m5` are from the fixed host. We keep these runs because they show the failure.

- The ramp was clean up to about 425 requests per second. At 268 seconds every MySQL query took about 3 seconds, and `app.log` has the slow statements. lararoc then served no request inside the 5-second timeout for the rest of the run. Its CPU stayed at 100%, and its memory grew to 2.9 GiB.
- A 3-second `docker pause` of MySQL at 400 requests per second gave the same result. The pool filled to 512 threads, and the app served about 100 requests per second until the load stopped. Laravel Rust 0.1.0 failed no request in the same test.
- The steady run is valid as a 50 requests per second result, because the pool stays small at that rate. lararoc used about twice the CPU of Laravel Rust.
