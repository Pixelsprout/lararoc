# Testing: Getting Started

- [Introduction](#introduction)
- [Environment](#environment)
- [Pure Tests](#pure-tests)
- [Feature Tests](#feature-tests)
    - [Writing a Feature Test](#writing-a-feature-test)
    - [Registering Feature Tests](#registering-feature-tests)
    - [How a Test Fails](#how-a-test-fails)
- [Running Tests](#running-tests)
    - [The Test Report](#the-test-report)
- [The Test Database](#the-test-database)
- [Fake Values in Tests](#fake-values-in-tests)

<a name="introduction"></a>
## Introduction

lararoc has two kinds of test, and two commands to run them:

- A pure test is a top-level `expect`. It needs no [host](installation.md#meet-lararoc), and `roc test main.roc` runs it.
- A feature test sends a request through the host to the app and asserts on the response. `roc main.roc test` runs it.

Use a pure test to check a pure value, such as a config section, a policy ability, or a model's props, and a feature test to check the app the way a browser or an API client sees it.

Like a route, a feature test is app data. Its code is compiled into the app executable, but the `test` command runs only in the testing environment.

<a name="environment"></a>
## Environment

`roc main.roc test` starts only when `APP_ENV` is `testing`. The host looks for `APP_ENV` in the process environment first, then in `.env.testing`, then in `.env`, so keep a `.env.testing` file in the app root with `APP_ENV=testing` and the values for the tests:

```ini
APP_ENV=testing
APP_DEBUG=true
BCRYPT_ROUNDS=4
BROADCAST_CONNECTION=discard
CACHE_STORE=memory
SESSION_DRIVER=memory
DB_CONNECTION=sqlite
DATABASE_URL=sqlite://storage/app/database.sqlite?mode=rwc
```

`.env.testing` also selects the test database, which is SQLite in a new application. To run the tests on PostgreSQL or MySQL, set both `DB_CONNECTION` and a `DATABASE_URL` for that database in the process environment. You need both, because `DATABASE_URL` sets the default connection whatever its name.

To set an environment variable for a single test, call `.with_env` on it. The value overrides `.env.testing` for that test's application only:

```roc
without_debug_a_failure_is_the_plain_500 : Test
without_debug_a_failure_is_the_plain_500 = Test.new("without debug a failure is the plain 500", |{}| {
	_ = Test.get!("/framework-failure")
		.assert_status!(500)
		.assert_see!("Server Error")
		.assert_dont_see!("missing_rows")
	Ok({})
}).with_env("APP_DEBUG", "false")
```

<a name="pure-tests"></a>
## Pure Tests

Write a pure test in any module of the app, next to the code that it checks. The notes app tests its note policy in `policies/NotePolicy.roc`:

```roc
NotePolicy := [].{
	view : User, Note -> Auth.Access
	view = owns
}

owns : User, Note -> Auth.Access
owns = |user, note| if user.id == note.user_id Allow else Deny

expect NotePolicy.view(user(1), note(1)) == Allow
expect NotePolicy.view(user(2), note(1)) == Deny
```

Run every pure test of the app:

```shell
roc test main.roc
```

A pure test cannot call a hosted effect, because `roc test` runs with no host. To test a config section, build an Env with `Config.Env.from_pairs` instead, as the [configuration documentation](configuration.md#testing-a-section) shows.

> [!WARNING]
> Do not put `expect` inside an effectful function, because a `speed` build drops it. Use a feature test assertion instead.

<a name="feature-tests"></a>
## Feature Tests

<a name="writing-a-feature-test"></a>
### Writing a Feature Test

Put the feature tests in `tests/`, one file per resource. Each one is a `Test` value that you build with `Test.new`, which accepts a name and a body of type `{} => Try({}, Laravel.Error)`:

```roc
import pf.Test
import ../models/User as User

Authentication := [].{
	the_login_page_renders : Test
	the_login_page_renders = Test.new("the login page renders", |{}| {
		_ = Test.get!("/login").assert_inertia!(|page| page.component("Auth/Login"))
		Ok({})
	})

	a_user_logs_in : Test
	a_user_logs_in = Test.new("a user logs in", |{}| {
		user = User.factory().create!()?
		_ = Test.post("/login")
			.form({ email: user.email, password: "password" })
			.send!()
			.assert_redirect_to!("/notes")
			.assert_authenticated!()
		Ok({})
	})
}
```

Each assertion returns the response, so you can keep chaining. Bind the last response to `_`, then return `Ok({})`. For the requests and assertions, see the [HTTP tests documentation](http-tests.md). Factories and the database assertions are in the [database testing documentation](database-testing.md).

<a name="registering-feature-tests"></a>
### Registering Feature Tests

`tests/Tests.roc` collects every feature test in a list named `all`:

```roc
import pf.Test
import Authentication
import NoteCrud

Tests := [].{
	all : List(Test)
	all = [
		Authentication.the_login_page_renders,
		Authentication.a_user_logs_in,
		NoteCrud.a_user_creates_a_note,
	]
}
```

The bootstrap file then passes that list to the `tests` field of `Application`:

```roc
import tests/Tests

application : Application
application = Application.{
	# ...
	tests: Tests.all,
}
```

If a test has an empty name, or two tests share a name, the [application check](structure.md#the-application-check) fails, so `roc check` catches the mistake before the tests run.

<a name="how-a-test-fails"></a>
### How a Test Fails

If an assertion fails, it records the failure and the test keeps running, so the host reports all of the test's failures together at the end.

A test also fails when:

- the body returns an `Err`,
- a response has a server error status (5xx) and no assertion read that response,
- the host still keeps a failure handle after the test.

If you expect a 500, assert it with `.assert_status!(500)` and the test passes.

<a name="running-tests"></a>
## Running Tests

Run the pure tests first, then the feature tests:

```shell
roc test main.roc
roc main.roc test
```

If `APP_ENV` isn't `testing`, the command stops with a message and exit code 1. To set it for one run, put it on the command line:

```shell
APP_ENV=testing roc main.roc test
```

The feature tests run one at a time, in the order of the `all` list.

<a name="the-test-report"></a>
### The Test Report

The report has one `PASS` or `FAIL` line for each test, each failure message under its test, and a total:

```shell
PASS  the login page renders  (3 ms)
FAIL  a user logs in  (5 ms)
      - expected a user to be logged in, but the session has none

Tests: 1 failed, 1 passed, 2 total (8 ms)
```

The exit code is 1 if a test failed, and 0 if every test passed.

<a name="the-test-database"></a>
## The Test Database

Each feature test gets a new application and a migrated, empty test database, and the host discards the test's changes when the test ends, so a row that one test creates is gone by the next test. To create rows and check them in a test, see the [database testing documentation](database-testing.md).

> [!WARNING]
> Do not send a request from inside `DB.transaction!` in a test body. The test database has one connection, so the request waits and then fails.

<a name="fake-values-in-tests"></a>
## Fake Values in Tests

The `Fake` functions, such as `Fake.name!` and `Fake.sentence!`, give fake values for a factory. In a feature test, the host seeds the generator from the test name, so every run of a test gets the same fake values, and renaming the test changes them.

`Fake.unique_email!` never repeats an address within one test. The [factories documentation](factories.md) covers the rest of the `Fake` functions.
