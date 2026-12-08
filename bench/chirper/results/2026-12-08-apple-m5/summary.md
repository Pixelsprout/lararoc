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
date: 2026-12-08T05:39:21Z
machine: Apple M5, 10 cpus, 16 GiB
docker: 29.5.3, 10 cpus, 10418655232 bytes, linux/aarch64
upstream: 820bd6cde24f4b7cd7d0956874f724309ea0cb3e
lararoc: 155d8c41a2d43696e6ef72d71e88cd3332f41288 with uncommitted changes
image lararoc: sha256:34b9f24d3214a4ca8e3d26e58d7091dfd12fbe11660e741c8e4b42f791368e93
date: 2026-12-08T06:13:28Z
machine: Apple M5, 10 cpus, 16 GiB
docker: 29.5.3, 10 cpus, 10418655232 bytes, linux/aarch64
upstream: 820bd6cde24f4b7cd7d0956874f724309ea0cb3e
lararoc: 155d8c41a2d43696e6ef72d71e88cd3332f41288 with uncommitted changes
image lararoc: sha256:34b9f24d3214a4ca8e3d26e58d7091dfd12fbe11660e741c8e4b42f791368e93
date: 2026-12-08T06:34:10Z
machine: Apple M5, 10 cpus, 16 GiB
docker: 29.5.3, 10 cpus, 10418655232 bytes, linux/aarch64
upstream: 820bd6cde24f4b7cd7d0956874f724309ea0cb3e
lararoc: 155d8c41a2d43696e6ef72d71e88cd3332f41288 with uncommitted changes
image lararoc: sha256:82aa196405cd260ab9ad26a9a41c944d8187cfee82775c827f0006beaf76b613
```

## Ramp: 1 to 2,000 requests per second over 20 minutes

| App | Peak RPS (best clean 10 s window) | p50 ms | p95 ms | p99 ms | Window drops | HTTP failures (run) | Dropped (run) | Peak app CPU | Peak app memory |
| --- | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: |
| laravel-php | 227.3 | 1,966.99 | 2,348.06 | 2,388.14 | 239 | 172,209 | 868,616 | 106.2% | 292.3 MiB |
| laravel-rust | 1,989.8 | 0.57 | 1.89 | 13.12 | 0 | 0 | 38 | 70.5% | 28.6 MiB |
| laravel-rust-pin-musl | 1,991.5 | 0.59 | 1.53 | 5.38 | 0 | 0 | 76 | 42.8% | 18.4 MiB |
| lararoc | 1,990.9 | 0.59 | 1.62 | 8.02 | 0 | 0 | 0 | 71.1% | 74.4 MiB |

## Steady: 50 requests per second for 5 minutes

| App | RPS (best 10 s window) | p50 ms | p95 ms | p99 ms | HTTP failures (run) | Peak app CPU | Peak app memory |
| --- | ---: | ---: | ---: | ---: | ---: | ---: | ---: |
| laravel-php | 50.0 | 7.44 | 11.71 | 13.13 | 0 | 35.0% | 111.9 MiB |
| laravel-rust | 50.1 | 2.73 | 4.50 | 5.60 | 0 | 6.3% | 7.9 MiB |
| laravel-rust-pin-musl | 50.0 | 2.70 | 4.35 | 4.82 | 0 | 6.5% | 6.9 MiB |
| lararoc | 50.1 | 2.99 | 4.36 | 5.32 | 0 | 8.4% | 49.5 MiB |

## Other containers (peak CPU, peak memory)

| Run | MySQL | Edge | k6 |
| --- | ---: | ---: | ---: |
| lararoc-ramp | 24.0%, 475 MiB | 16.3%, 19 MiB | 95.6%, 785 MiB |
| lararoc-steady | 8.2%, 474 MiB | 3.9%, 18 MiB | 16.5%, 108 MiB |
| laravel-php-ramp | 7.0%, 474 MiB | 5.1%, 46 MiB | 42.3%, 775 MiB |
| laravel-php-steady | 2.2%, 454 MiB | 1.3%, 18 MiB | 6.5%, 108 MiB |
| laravel-rust-pin-musl-ramp | 23.1%, 513 MiB | 15.9%, 19 MiB | 92.4%, 736 MiB |
| laravel-rust-pin-musl-steady | 4.4%, 444 MiB | 3.3%, 18 MiB | 15.4%, 109 MiB |
| laravel-rust-ramp | 39.3%, 519 MiB | 31.0%, 20 MiB | 113.1%, 715 MiB |
| laravel-rust-steady | 4.2%, 445 MiB | 2.9%, 18 MiB | 15.2%, 109 MiB |

## Notes

- `laravel-rust-pin`, the glibc build of the Laravel Rust that lararoc pins, did not run in this session. To save time we kept `laravel-rust-pin-musl` as the control instead, because it has the same libc as lararoc.
- The lararoc runs use the host with mimalloc and at most 8 Roc threads per core. The runs from before those fixes are in `../2026-12-08-apple-m5-unbounded`. `env.txt` names the lararoc commit "with uncommitted changes", because the fixes were not committed when the runs started.
- The `laravel-rust` ramp ran before `run.sh` set `MYSQL_DATABASE`. Laravel Rust's `migrate` created the database itself, so the setup was the same.
- Laravel PHP ran `php artisan octane:frankenphp` with 4 workers, after `config:cache` and `route:cache`. Laravel Cloud starts Octane itself, and the upstream repository does not give its command.
- Every container ran on one Docker Desktop VM. The app had its own CPU limit, but MySQL, the edge and k6 shared the VM's 10 CPUs with it.
