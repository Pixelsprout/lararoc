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

- A pure test is a top-level `expect`. It needs no host, and `roc test main.roc` runs it.
- A feature test sends a request through the host to the app and asserts on the response. `roc main.roc test` runs it.

A pure test checks a pure value, such as a config section, a policy ability, or the props of a model. A feature test checks the app as a browser or an API client sees it.

A feature test is app data, like a route. The test code is in the app executable, and the `test` command runs only in the testing environment.

<a name="environment"></a>
## Environment

`roc main.roc test` starts only when `APP_ENV` is `testing`. The host reads `APP_ENV` from the process environment first, then from `.env.testing`, then from `.env`. Keep a `.env.testing` file in the app root with `APP_ENV=testing` and the values for the tests:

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

`.env.testing` also selects the test database. To run the tests on PostgreSQL or MySQL, set `DB_CONNECTION` and a `DATABASE_URL` for that database in the process environment. `.env.testing` sets a SQLite `DATABASE_URL`, and `DATABASE_URL` sets the default connection whatever its name.

To set an environment variable for one test only, call `.with_env` on the test. The value replaces the value from `.env.testing` for the application of that test:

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

A pure test is a top-level `expect` in any module of the app. Put it next to the code that it checks:

```roc
owns : User, Note -> Auth.Access
owns = |user, note| if user.id == note.user_id Allow else Deny

expect NotePolicy.view(user(1), note(1)) == Allow
expect NotePolicy.view(user(2), note(1)) == Deny
```

Run every pure test of the app:

```shell
roc test main.roc
```

A pure test cannot call a hosted effect, because `roc test` runs with no host. To test a config section, build an Env with `Config.Env.from_pairs`. The [configuration documentation](configuration.md#testing-a-section) shows an example.

> [!WARNING]
> Do not put `expect` inside an effectful function. A `speed` build drops it. Use a feature test assertion instead.

<a name="feature-tests"></a>
## Feature Tests

<a name="writing-a-feature-test"></a>
### Writing a Feature Test

Put the feature tests in `tests/`, one file for each resource. A feature test is a `Test` value. `Test.new` takes the name and the body. The body has the type `{} => Try({}, Laravel.Error)`:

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

Each assertion returns the response, so the chain continues. Bind the last response to `_`, then return `Ok({})`. The [HTTP tests documentation](http-tests.md) describes the requests and the assertions. The [database testing documentation](database-testing.md) describes the factories and the database assertions.

<a name="registering-feature-tests"></a>
### Registering Feature Tests

`tests/Tests.roc` holds the list `all`:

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

The bootstrap file gives the list to the `tests` field of the Application:

```roc
import tests/Tests

application : Application
application = Application.{
	# ...
	tests: Tests.all,
}
```

The Application check rejects a test with an empty name and two tests with the same name.

<a name="how-a-test-fails"></a>
### How a Test Fails

A failed assertion records a failure, and the test continues to its end. The host reports every failure of the test when the test ends.

A test also fails when:

- the body returns an `Err`,
- a response has a server error status (5xx) and no assertion read that response,
- the host still keeps a failure handle after the test.

To expect a 500, assert it with `.assert_status!(500)`. The test then passes.

<a name="running-tests"></a>
## Running Tests

Run the pure tests first, then the feature tests:

```shell
roc test main.roc
roc main.roc test
```

If `APP_ENV` is not `testing`, the command stops with a message and exit code 1. You can set it on the command line:

```shell
APP_ENV=testing roc main.roc test
```

The host does not run the pure tests. `roc main.roc test` runs only the feature tests.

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

Each feature test gets a new application and a migrated test database. Each test starts with an empty database, and the host discards the changes of the test when it ends. A row that one test creates is not in the next test. The [database testing documentation](database-testing.md) has the details.

> [!WARNING]
> Do not send a request from inside `DB.transaction!` in a test body. The test database has one connection, so the request waits and then fails.

<a name="fake-values-in-tests"></a>
## Fake Values in Tests

The `Fake` functions give fake values for a factory, such as `Fake.name!` and `Fake.sentence!`. In a feature test, the host seeds the generator from the test name. Each run of a test therefore gets the same fake values. A new test name gives other values.

`Fake.unique_email!` does not give the same address two times in one test. The [factories documentation](factories.md) describes the `Fake` functions.
