## Notes

- `laravel-rust-pin`, the glibc build of the Laravel Rust that lararoc pins, did not run in this session. To save time we kept `laravel-rust-pin-musl` as the control instead, because it has the same libc as lararoc.
- The lararoc runs use the host with mimalloc and at most 8 Roc threads per core. The runs from before those fixes are in `../2026-12-08-apple-m5-unbounded`. `env.txt` names the lararoc commit "with uncommitted changes", because the fixes were not committed when the runs started.
- The `laravel-rust` ramp ran before `run.sh` set `MYSQL_DATABASE`. Laravel Rust's `migrate` created the database itself, so the setup was the same.
- Laravel PHP ran `php artisan octane:frankenphp` with 4 workers, after `config:cache` and `route:cache`. Laravel Cloud starts Octane itself, and the upstream repository does not give its command.
- Every container ran on one Docker Desktop VM. The app had its own CPU limit, but MySQL, the edge and k6 shared the VM's 10 CPUs with it.
