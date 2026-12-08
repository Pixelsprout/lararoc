## Notes

These are the first lararoc runs. The host ran each request on its own thread from tokio's blocking pool, with no bound, and used musl's malloc. Both are fixed now. The results in `../2026-12-08-apple-m5` are from the fixed host. We keep these runs because they show the failure.

- The ramp was clean up to about 425 requests per second. At 268 seconds every MySQL query took about 3 seconds, and `app.log` has the slow statements. lararoc then served no request inside the 5-second timeout for the rest of the run. Its CPU stayed at 100%, and its memory grew to 2.9 GiB.
- A 3-second `docker pause` of MySQL at 400 requests per second gave the same result. The pool filled to 512 threads, and the app served about 100 requests per second until the load stopped. Laravel Rust 0.1.0 failed no request in the same test.
- The steady run is valid as a 50 requests per second result, because the pool stays small at that rate. lararoc used about twice the CPU of Laravel Rust.
