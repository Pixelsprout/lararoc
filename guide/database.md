# Database: Getting Started

- [Introduction](#introduction)
- [Configuration](#configuration)
    - [SQLite Configuration](#sqlite-configuration)
    - [PostgreSQL Configuration](#postgresql-configuration)
    - [MySQL Configuration](#mysql-configuration)
    - [Adding a Connection](#adding-a-connection)
- [Running Commands on a Connection](#running-commands-on-a-connection)
- [Database Transactions](#database-transactions)
- [Database Failures](#database-failures)

<a name="introduction"></a>
## Introduction

lararoc builds on Laravel Rust's database layer. The [host](installation.md#meet-lararoc) opens the connections, builds the SQL, and runs the framework's migration commands, and you read and write rows through [models](models.md) and [query chains](queries.md).

SQLite, PostgreSQL, and MySQL are all supported. Raw SQL isn't supported yet, so every query goes through a model, and the `DB` module has just one function: `DB.transaction!`.

<a name="configuration"></a>
## Configuration

Two variables in `.env` select the default connection:

| Variable | Value |
| --- | --- |
| `DB_CONNECTION` | The name of the default connection, such as `sqlite`, `postgres`, or `mysql`. |
| `DATABASE_URL` | The URL of the database for that connection. |

The framework's default connection is `postgres`, but the starter's `.env.example` sets `sqlite`, so a new application runs without a database server. For how the host reads `.env`, see the [configuration documentation](configuration.md#environment-configuration).

<a name="sqlite-configuration"></a>
### SQLite Configuration

A SQLite URL gives the path to the database file, relative to the application root:

```shell
DB_CONNECTION=sqlite
DATABASE_URL=sqlite://storage/app/database.sqlite?mode=rwc
```

The `mode=rwc` parameter tells SQLite to create the file if it does not exist.

<a name="postgresql-configuration"></a>
### PostgreSQL Configuration

A PostgreSQL URL holds the user, the server, and the database:

```shell
DB_CONNECTION=postgres
DATABASE_URL=postgres://postgres@127.0.0.1/laravel
```

If the database does not exist, `migrate` asks whether to create it. Pass `--force` to skip the question.

<a name="mysql-configuration"></a>
### MySQL Configuration

A MySQL URL holds the user, the server, the port, and the database. If the user has a password, put it after the user name, as in `root:secret@`:

```shell
DB_CONNECTION=mysql
DATABASE_URL=mysql://root@127.0.0.1:3306/laravel
```

lararoc is tested on MySQL 8.4. As with PostgreSQL, `migrate` offers to create a missing database, and `--force` creates it without asking.

<a name="adding-a-connection"></a>
### Adding a Connection

To add a named connection, give the `Application`'s `config` field a `database` section. A section is a pure function of the Env that returns a `Config.Database`, which is a list of steps the host replays on top of the framework's database section:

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

| Step | Effect |
| --- | --- |
| `Config.Database.from_env(env)` | Starts from the framework section, as the Env sets it. |
| `.add_connection(name, connection)` | Adds the connection `name`. `Config.Connection.new(url)` makes the connection from a URL. |
| `.apply_env(env)` | Applies the Env again to the default connection (the one `DB_CONNECTION` names), so the `.env` values override it. Any other added connection keeps its URL. |

Then name the section in `main.roc`:

```roc
application : Application
application = Application.{
	config: Application.Sections.{
		database: Database.database,
	},
	# ...
}
```

Without a `database` section, the host uses `Config.Database.from_env(env)`. `Config.Database` is opaque, so you can't read the connections back. For the framework's own database section, see the [configuration documentation](configuration.md#database).

<a name="running-commands-on-a-connection"></a>
## Running Commands on a Connection

The framework database commands use the default connection. To run one on another connection, pass the connection name with `--database`:

```shell
roc main.roc migrate --database=postgres
roc main.roc migrate:status --database=postgres
```

`migrate`, `migrate:fresh`, `migrate:status`, and `schema:dump` all accept `--database`. If you name a connection that does not exist, the command stops and says the connection is not defined. For what each command does, see the [migrations documentation](migrations.md#running-migrations).

<a name="database-transactions"></a>
## Database Transactions

`DB.transaction!` runs a function inside one database transaction:

```roc
DB.transaction! : (() => Try(a, Laravel.Error)) => Try(a, Laravel.Error)
```

If the function returns `Ok`, the host commits the transaction and `DB.transaction!` returns the value. If the function returns `Err`, the host rolls back the transaction and `DB.transaction!` returns the error:

```roc
import pf.DB

note = DB.transaction!(|| {
	created = Note.create!({ user_id: user_id, title: form.title, body: form.body })?
	_ = Note.query().filter({ user_id: user_id, title: "Draft" }).delete!()?
	Ok(created)
})?
```

The function accepts no transaction argument. Instead, every model verb inside it joins the transaction, and so does any listener it dispatches.

> [!WARNING]
> Nested transactions aren't supported yet. A `DB.transaction!` inside another `DB.transaction!` returns `Framework(failure)`.

> [!NOTE]
> In a feature test, send requests outside `DB.transaction!`, because a request sent from inside waits for the transaction and then fails.

<a name="database-failures"></a>
## Database Failures

Every database failure is `Framework(failure)` in `Laravel.Error`. A lost connection, a unique violation, and a missing table all give the same tag, so you can't tell them apart. Pass the failure up with `?`, and the framework sends the response for it.

To check a value before you write it, such as an email address that must be unique, use the `Unique` rule in [validation](validation.md).
