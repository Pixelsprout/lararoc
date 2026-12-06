# A feature test is app data, and its assertions record

`roc test` on Roc 0.1.0 does not link the host, and an `expect` that calls an effectful function is a compile error, so a feature test cannot run there. A feature test is `Test.new("the api reports laravels version", run!)` with `run! : {} => Try({}, Error)`, in a file in `tests/`. `tests/Tests.roc` holds the list `all`, and the bootstrap file has `tests: Tests.all`. The host adds the command `test`, so `roc main.roc test` runs each feature test in the host. An assertion is a hosted effect, `Test.get!("/api/version").assert_ok!().assert_json!({ .. })`. It records a failure in the host and returns the response, so the chain continues, and the host reports each failed assertion when the test ends. We chose this because a framework assertion panics, a panic cannot cross Roc, and the form keeps the Laravel chain.

## Considered options

- **A second entry file, `Tests.roc`.** It keeps test code out of the app executable. Rejected: the app executable is the only entry point (ADR 0008), each registration is a field of the one bootstrap file (ADR 0001), and a shared Application between two entry files is not proven.
- **An assertion that returns `Try`.** `Test.get!(..).assert_ok!()?`. Rejected: it adds a tag that only a test uses to the closed `Error` union of the app (ADR 0002).
- **`expect` inside the test body.** Rejected: a `speed` build drops the `expect`, and a `dev` build prints one line with no file and no values and then continues.

## Consequences

- Test code is in the app executable. The `test` command starts only when `APP_ENV` is `testing`.
- An app has two test commands. `roc test main.roc` runs the pure tests with no host. `roc main.roc test` runs the feature tests. The developer runs the pure tests first; the host does not run them, because it cannot run a top-level `expect`.
- A test continues after a failed assertion. An `Err` from the body also fails the test.
- The test name is the text in the report and the seed of the fake values. The Application check reports an empty test name and a test name that occurs twice.
- Each feature test gets a new Laravel application and a test database that the host discards. The tests run one at a time, in list order.
- A test must not send a request from inside `DB.transaction!`. The test database has one connection, so the request waits and then fails.
- A fake of a subsystem is a mode of that subsystem in the host. A test effect turns it on, and app code does not change. No fake is defined yet.
- The host reads `APP_ENV` before `for_testing` forces it: the process first, then `.env.testing`, then `.env`. An app keeps a `.env.testing` with `APP_ENV=testing`.
- The host builds with `panic = "unwind"`, catches each assertion panic before it returns to Roc, and silences the panic hook for it. The host passes a hash of the Roc migration data as the migration fingerprint, so a changed migration rebuilds the test database.
- `Log` writes nothing in a feature test, as in a `#[laravel::test]`. Proven in `prototype/feature-test/`.
- `Test.request(path).acting_as(user)` sends only `user.id`. The host loads the guard row through the provider of the session guard, so a test user and a logged-in user come from the same columns (ADR 0019). An id with no row records a failed assertion.
- An `acting_as` user is not in the session, and redirects that the request follows keep that user after a logout (laravel-rust `TestRequest::acting_as`). A logout test logs in for real and sends the logout with `with_cookies_from`. The platform has no helper that seeds the session.
