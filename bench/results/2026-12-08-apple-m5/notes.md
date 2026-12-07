## Notes on this run

- In trial 1, one request to Laravel Go waited 30 seconds. Laravel Go then answered 503 and logged `GET /api/bench/posts took longer than 30s to answer`. oha waited for that request (`-w`), so its run took 33.5 s, and its requests/sec for that trial (1,510.9) divides by 33.5 s. The other 50,599 requests finished in the 20 seconds, about 2,530 per second. We did not find the cause. Trial 2 had no slow request.
- Each server used about 8.8 of the 10 CPUs during each run, and oha ran on the same CPUs. The CPU time of each request is close to its p50 latency, also with 1 client.
- Most of that CPU time is the SQLite query. SQLite runs the query with the covering index `posts_deleted_at_title_index` (deleted_at=?). All 10,000 rows match `deleted_at IS NULL`, so SQLite reads 10,000 index entries and sorts them by `id` in a temporary B-tree. The schema comes from the basic-crud-rust migrations, and nobody ran `ANALYZE`.
- The two Laravel Rust builds and lararoc use the SQLite C library through sqlx. Laravel Go uses modernc.org/sqlite, a translation of SQLite to Go. The query cost dominates, so this workload compares the SQLite drivers more than the frameworks.
