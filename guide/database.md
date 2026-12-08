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

lararoc uses the database layer of Laravel Rust. The host opens the connections, builds the SQL, and runs the framework migration commands. An application reads and writes rows through its [models](models.md) and [query chains](queries.md).

The platform supports SQLite, PostgreSQL, and MySQL. The `DB` module has one function, `DB.transaction!`. There is no raw SQL API, so every query goes through a model.

<a name="configuration"></a>
## Configuration

Two variables in `.env` select the default connection:

| Variable | Value |
| --- | --- |
| `DB_CONNECTION` | The name of the default connection, such as `sqlite`, `postgres`, or `mysql`. |
| `DATABASE_URL` | The URL of the database for that connection. |

The framework default connection is `postgres`. The `.env.example` file of the starter sets `sqlite`, so a new application runs with no database server. The [configuration documentation](configuration.md#environment-configuration) describes how the host reads `.env`.

<a name="sqlite-configuration"></a>
### SQLite Configuration

A SQLite URL names the database file, relative to the application root:

```shell
DB_CONNECTION=sqlite
DATABASE_URL=sqlite://storage/app/database.sqlite?mode=rwc
```

The `mode=rwc` parameter tells SQLite to create the file if it does not exist.

<a name="postgresql-configuration"></a>
### PostgreSQL Configuration

A PostgreSQL URL names the user, the server, and the database:

```shell
DB_CONNECTION=postgres
DATABASE_URL=postgres://postgres@127.0.0.1/laravel
```

If the database does not exist, `migrate` asks if it must create it. Pass `--force` to create it without the question.

<a name="mysql-configuration"></a>
### MySQL Configuration

A MySQL URL names the user, the server, the port, and the database. Put the password after the user name, such as `root:secret@`:

```shell
DB_CONNECTION=mysql
DATABASE_URL=mysql://root@127.0.0.1:3306/laravel
```

lararoc is tested on MySQL 8.4. As with PostgreSQL, `migrate` asks if it must create a missing database, and `--force` creates it without the question.

<a name="adding-a-connection"></a>
### Adding a Connection

To add a named connection, give the `config` field of the `Application` a `database` section. A section is a pure function of the Env. It returns a `Config.Database` value, which is a list of steps that the host replays on the framework's database section:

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
| `.apply_env(env)` | Applies the Env again to the default connection, the one that `DB_CONNECTION` names, so the `.env` values win over it. An added connection that is not the default keeps its URL. |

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

`Config.Database` is opaque. The application cannot read the connections back. If the `config` field has no `database` section, the host uses `Config.Database.from_env(env)`. The [configuration documentation](configuration.md#database) describes the framework sections.

<a name="running-commands-on-a-connection"></a>
## Running Commands on a Connection

The framework database commands use the default connection. To run one on another connection, pass the connection name with `--database`:

```shell
roc main.roc migrate --database=postgres
roc main.roc migrate:status --database=postgres
```

`migrate`, `migrate:fresh`, `migrate:status`, and `schema:dump` take `--database`. An unknown connection name stops the command with a message that the connection is not defined. The [migrations documentation](migrations.md#running-migrations) lists the commands.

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

The function takes no transaction argument. Each model verb inside it joins the transaction, and so does a listener that the function dispatches.

> [!WARNING]
> A `DB.transaction!` inside another `DB.transaction!` returns `Framework(failure)`. The platform does not support nested transactions.

> [!NOTE]
> A feature test must not send a request from inside `DB.transaction!`. The request waits for the transaction and fails.

<a name="database-failures"></a>
## Database Failures

Every database failure is `Framework(failure)` in `Laravel.Error`. A lost connection, a unique violation, and a missing table give the same tag, so an application cannot tell them apart. Pass the failure up with `?`.

To check a value before a write, such as a unique email address, use the `Unique` rule in [validation](validation.md).
