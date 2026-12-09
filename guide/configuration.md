# Configuration

- [Introduction](#introduction)
- [Environment Configuration](#environment-configuration)
    - [Reading the Environment](#reading-the-environment)
    - [Typed Values](#typed-values)
    - [The Testing Environment](#the-testing-environment)
- [Config Sections](#config-sections)
    - [Defining a Section](#defining-a-section)
    - [Reading a Section](#reading-a-section)
    - [Required Values](#required-values)
- [Framework Sections](#framework-sections)
    - [CORS](#cors)
    - [Database](#database)
    - [Other Framework Sections](#other-framework-sections)
- [Application Values](#application-values)
- [Testing a Section](#testing-a-section)

<a name="introduction"></a>
## Introduction

A config section is a pure Roc function: it accepts the environment, which the platform calls the Env, and returns a record. The [host](installation.md#meet-lararoc) reads the Env once, before it runs a command, and runs the section when you read it.

Each section lives in a file under `config/`, and one file can hold several related sections, such as `Services.sentry` and `Services.mailer`. A section has no effects, so you can test it with `expect`.

<a name="environment-configuration"></a>
## Environment Configuration

Before it runs a command, the host builds the Env from the process environment and the `.env` file in the directory you run it from. The `.env` file has the same format as a Laravel `.env` file.

Keep `.env` out of version control, because it holds the application key and other secrets. Commit `.env.example` instead, with the keys and safe defaults.

<a name="reading-the-environment"></a>
### Reading the Environment

`Config.Env` has three functions that read a string:

| Function | Type | Result |
| --- | --- | --- |
| `env.get(key)` | `Try(Str, [Missing])` | The value, or `Missing`. |
| `env.get_or(key, default)` | `Str` | The value, or the default. |
| `env.require(key)` | `Try(Str, [MissingEnv(Str)])` | The value, or `MissingEnv` with the key. |

If a key occurs twice, the last value wins. A blank value reads as missing, as Laravel Rust reads it. The values `null`, `empty`, `(null)`, and `(empty)` also read as missing, in any letter case. PHP Laravel is different: there, `empty` and `(empty)` give an empty string.

<a name="typed-values"></a>
### Typed Values

The Env also reads booleans and unsigned integers:

| String form | Boolean form | Integer form |
| --- | --- | --- |
| `get` | `bool` | `u64` |
| `get_or` | `bool_or` | `u64_or` |
| `require` | `require_bool` | `require_u64` |

A value that does not parse reads as missing. For example, `env.u64("PORT")` gives `Missing` for `PORT=eighty`, and `env.require_u64("PORT")` gives `MissingEnv("PORT")`.

<a name="the-testing-environment"></a>
### The Testing Environment

The feature tests run with `APP_ENV=testing`. Put the values for the tests in `.env.testing`, such as an in-memory session driver and a low bcrypt cost:

```ini
APP_ENV=testing
BCRYPT_ROUNDS=4
SESSION_DRIVER=memory
CACHE_STORE=memory
DB_CONNECTION=sqlite
DATABASE_URL=sqlite://storage/app/database.sqlite?mode=rwc
```

For how the feature tests run, see the [testing documentation](testing.md).

<a name="config-sections"></a>
## Config Sections

<a name="defining-a-section"></a>
### Defining a Section

A section is a function from `Config.Env` to a record. Put it in a file under `config/`. The file defines a nominal type with the file's name, and the section is a value of that type:

```roc
import pf.Config
import pf.Nullable

Services := [].{
	sentry : Config.Env -> { dsn : Nullable(Str) }
	sentry = |env| { dsn: Nullable.from_try(env.get("SENTRY_DSN")) }
}
```

A section you define needs no registration, because you read it by its function.

<a name="reading-a-section"></a>
### Reading a Section

Call `Config.get!` with the section function. The function is the key, so the result has the section's type:

```roc
import pf.Config
import pf.Response
import pf.Route
import ../config/Services as Services

Route.get("/sentry", |_request| Ok(Response.json(Config.get!(Services.sentry))))
```

`Config.get!` is the only way to read the Env. No effect returns the whole Env or one variable.

<a name="required-values"></a>
### Required Values

If a section needs a value, return a `Try` from the section. Use `env.require` and `?`:

```roc
mailer : Config.Env -> Try({ host : Str, port : U64 }, [MissingEnv(Str)])
mailer = |env| Ok({ host: env.require("MAIL_HOST")?, port: env.u64_or("MAIL_PORT", 587) })
```

Then `Config.get!(Services.mailer)?` gives `MissingEnv("MAIL_HOST")` at the first read if the value is missing.

<a name="framework-sections"></a>
## Framework Sections

Laravel Rust has its own config sections, and you can set two of them in the `config` field of `Application`:

```roc
application : Application
application = Application.{
	config: Application.Sections.{
		cors: Cors.cors,
		database: Database.database,
	},
	# ...
}
```

If you leave out a field, the framework default applies.

<a name="cors"></a>
### CORS

`config.cors` returns `Config.Cors`. Each field has the framework default, so you write only the fields you change:

| Field | Type | Default |
| --- | --- | --- |
| `paths` | `List(Str)` | `["api/*"]` |
| `methods` | `Config.Allowed` | `Any` |
| `origins` | `Config.Allowed` | `Any` |
| `origin_patterns` | `List(Str)` | `[]` |
| `headers` | `Config.Allowed` | `Any` |
| `exposed_headers` | `List(Str)` | `[]` |
| `max_age` | `[NoMaxAge, Seconds(U64)]` | `NoMaxAge` |
| `credentials` | `Bool` | `Bool.False` |

`Config.Allowed` is `[Any, Only(List(Str))]`.

```roc
import pf.Config

Cors := [].{
	cors : Config.Env -> Config.Cors
	cors = |_env| Config.Cors.{
		origins: Only(["https://example.com"]),
		max_age: Seconds(600),
	}
}
```

<a name="database"></a>
### Database

`config.database` returns `Config.Database`. It is a list of steps that the host replays on the framework's database section. Start from the Env, add a connection by name, then apply the Env again so that `.env` values win:

```roc
import pf.Config

Database := [].{
	database : Config.Env -> Config.Database
	database = |env|
		Config.Database.from_env(env)
			.add_connection("postgres", Config.Connection.new("postgres://postgres@127.0.0.1/laravel"))
			.apply_env(env)
}
```

`Config.Database` is opaque, so you can't read the fields you set. For the connections, see the [database documentation](database.md).

<a name="other-framework-sections"></a>
### Other Framework Sections

The other framework sections, such as the session, the cache, and the mailer, have no Roc API yet, so you set them with their `.env` keys, which fall back to the Laravel Rust defaults.

<a name="application-values"></a>
## Application Values

`Config.app!()` returns `Config.App`, a record with the application's `name`, `env`, `debug`, and `url`:

```roc
share! = |_request| Ok({ name: Config.app!().name })
```

<a name="testing-a-section"></a>
## Testing a Section

A section is a pure function, so you can test it with `expect` and `roc test main.roc`. Build an Env from pairs with `Config.Env.from_pairs`:

```roc
dsn_of : List((Str, Str)) -> Str
dsn_of = |pairs| match Services.sentry(Config.Env.from_pairs(pairs)).dsn {
	Value(text) => text
	Null => "null"
}

expect dsn_of([("SENTRY_DSN", "https://key@sentry.example/1")]) == "https://key@sentry.example/1"
expect dsn_of([("SENTRY_DSN", "")]) == "null"
```
