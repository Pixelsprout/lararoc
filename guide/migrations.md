# Database: Migrations

- [Introduction](#introduction)
- [Generating Migrations](#generating-migrations)
    - [Registering Migrations](#registering-migrations)
- [Migration Structure](#migration-structure)
- [Running Migrations](#running-migrations)
    - [Dropping All Tables and Migrating](#dropping-all-tables-and-migrating)
    - [Forcing Migrations to Run in Production](#forcing-migrations-to-run-in-production)
- [Tables](#tables)
    - [Creating Tables](#creating-tables)
    - [Updating Tables](#updating-tables)
    - [Dropping Tables](#dropping-tables)
    - [Framework Tables](#framework-tables)
- [Columns](#columns)
    - [Available Column Types](#available-column-types)
    - [Column Modifiers](#column-modifiers)
- [Indexes](#indexes)
- [Foreign Key Constraints](#foreign-key-constraints)
- [Limitations](#limitations)

<a name="introduction"></a>
## Introduction

A migration is a named list of schema operations that changes the database one time. In Laravel, a migration has an `up` method that runs code. In lararoc, a migration is pure schema data. The host replays the schema operations inside a transaction, and Roc does not run during `migrate`.

A migration cannot insert or change rows. Use the [seeder](seeding.md) or a [command](console.md) for that work.

<a name="generating-migrations"></a>
## Generating Migrations

Use the `make:migration` command to generate a migration. It writes the file to `database/migrations` and registers it in `Migrations.roc`, so the migration runs on the next `migrate`:

```shell
roc main.roc make:migration create_flights_table
```

The command guesses the table from the migration name. A name like `create_flights_table` or `create_flights` starts a `Schema.create("flights", ..)` with an `id` and timestamps. A name like `add_destination_to_flights_table` starts a `Schema.table("flights", [])`, taking the table after the last `_to_`, `_from_` or `_in_`. If it cannot guess a table, the migration starts empty. You can also name the table yourself:

```shell
roc main.roc make:migration create_flights_table --create=flights
roc main.roc make:migration add_destination_to_flights_table --table=flights
```

The file name is `M`, then the migration name, then `.roc`, and the migration name starts with the current UTC time. The module name is the file name. Roc cannot read a module name, so the migration holds its name a second time, as a string, without the `M`. Once you fill in the columns, a migration looks like this:

```text
database/migrations/M2026_12_06_000000_create_notes_table.roc
```

```roc
import pf.Migration
import pf.Schema
import pf.Table

M2026_12_06_000000_create_notes_table := [].{
	migration : Migration
	migration = Migration.new("2026_12_06_000000_create_notes_table", [
		Schema.create("notes", [
			Table.id(),
			Table.foreign_id("user_id").constrained().cascade_on_delete(),
			Table.string("title"),
			Table.text("body").nullable(),
			Table.timestamps(),
		]),
	])
}
```

<a name="registering-migrations"></a>
### Registering Migrations

`database/migrations/Migrations.roc` lists every migration in `all`. `make:migration` adds the `import` line and the entry at the end of `all` for you:

```roc
import pf.Migration
import M0001_01_01_000000_create_users_table
import M0001_01_01_000001_create_cache_table
import M2026_12_06_000000_create_notes_table

Migrations := [].{
	all : List(Migration)
	all = [
		M0001_01_01_000000_create_users_table.migration,
		M0001_01_01_000001_create_cache_table.migration,
		M2026_12_06_000000_create_notes_table.migration,
	]
}
```

`main.roc` gives the list to the `migrations` field of the `Application`:

```roc
migrations: Migrations.all,
```

> [!WARNING]
> A migration that is not in `all` does not run, and no check finds it. If `Migrations.roc` is missing, or `all` holds anything but `<Module>.migration` entries, `make:migration` still writes the file but leaves the list alone. It prints the two lines for you to add instead.

The Application check reports a migration with an empty name and two migrations with the same name. It names each one by its position, such as `migration 1` and `migration 3`. An application can have at most 1,024 migrations.

<a name="migration-structure"></a>
## Migration Structure

`Migration.new` takes the migration name and a list of schema operations:

```roc
Migration.new : Str, List(Schema) -> Migration
```

A schema operation is one change to the database structure, such as the creation of a table. A migration can hold more than one. The users migration of the notes app creates two tables:

```roc
migration = Migration.new("0001_01_01_000000_create_users_table", [
	Schema.create("users", [
		Table.id(),
		Table.string("name"),
		Table.string("email").unique(),
		Table.timestamp("email_verified_at").nullable(),
		Table.string("password"),
		Table.remember_token(),
		Table.timestamps(),
	]),
	Schema.create("sessions", [
		Table.string("id").primary(),
		Table.big_integer("user_id").nullable().index(),
		Table.string("ip_address").length(45).nullable(),
		Table.text("user_agent").nullable(),
		Table.long_text("payload"),
		Table.timestamp("last_activity").index(),
	]),
])
```

Each migration runs in its own transaction. A failed migration rolls back and writes no row to the `migrations` table.

<a name="running-migrations"></a>
## Running Migrations

The framework owns the migration commands, the `migrations` table, and the batches:

```shell
roc main.roc migrate
roc main.roc migrate:status
```

The host runs the migrations in name order, not in list order. A second `migrate` runs only the pending migrations. Migrations are forward-only, so there is no `migrate:rollback`.

To run a command on a connection other than the default, pass `--database`. See [running commands on a connection](database.md#running-commands-on-a-connection).

`schema:dump` writes the schema of the database to a file. `schema:dump --prune` exits with an error.

<a name="dropping-all-tables-and-migrating"></a>
### Dropping All Tables and Migrating

`migrate:fresh` drops every table and then runs every migration:

```shell
roc main.roc migrate:fresh
```

Add `--seed` to `migrate` or `migrate:fresh` to run the [seeder](seeding.md) after the migrations:

```shell
roc main.roc migrate:fresh --seed
```

<a name="forcing-migrations-to-run-in-production"></a>
### Forcing Migrations to Run in Production

If `APP_ENV` is `production`, `migrate` and `migrate:fresh` ask for a confirmation. Pass `--force` to run them without the question:

```shell
roc main.roc migrate --force
```

<a name="tables"></a>
## Tables

<a name="creating-tables"></a>
### Creating Tables

`Schema.create` takes a table name and a list of table items. A table item is a column, a column group, or an index:

```roc
Schema.create("notes", [
	Table.id(),
	Table.string("title"),
	Table.timestamps(),
])
```

Every item of the list has the type `Table`. A zero-argument item has parentheses: `Table.id()`, `Table.timestamps()`, `Table.remember_token()`, and `Table.soft_deletes()`.

<a name="updating-tables"></a>
### Updating Tables

`Schema.table` changes a table that exists. Its list holds the new items:

```roc
Schema.table("notes", [
	Table.boolean("pinned"),
])
```

<a name="dropping-tables"></a>
### Dropping Tables

```roc
Schema.drop("notes")
Schema.drop_if_exists("notes")
```

<a name="framework-tables"></a>
### Framework Tables

`Cache.tables` and `Queue.tables` are the framework's own table lists for the database cache store and the database queue. Each has the type `List(Schema)`, so a migration takes it as its whole list:

```roc
import pf.Cache
import pf.Migration

M0001_01_01_000001_create_cache_table := [].{
	migration : Migration
	migration = Migration.new("0001_01_01_000001_create_cache_table", Cache.tables)
}
```

```roc
import pf.Migration
import pf.Queue

M0001_01_01_000002_create_jobs_table := [].{
	migration : Migration
	migration = Migration.new("0001_01_01_000002_create_jobs_table", Queue.tables)
}
```

<a name="columns"></a>
## Columns

<a name="available-column-types"></a>
### Available Column Types

Each item calls the Laravel blueprint method of the same name, in Roc casing:

| Item | Column |
| --- | --- |
| `Table.id()` | An auto-increment big integer primary key, `id`. |
| `Table.increments(name)`, `Table.big_increments(name)` | An auto-increment primary key. |
| `Table.integer(name)`, `Table.big_integer(name)` | An integer. |
| `Table.small_integer(name)`, `Table.tiny_integer(name)` | A small integer. |
| `Table.float(name)`, `Table.double(name)` | A floating point number. |
| `Table.boolean(name)` | A boolean. |
| `Table.char(name)`, `Table.string(name)` | A fixed or variable length string. |
| `Table.text(name)`, `Table.medium_text(name)`, `Table.long_text(name)` | Text. |
| `Table.json(name)` | JSON. |
| `Table.date(name)`, `Table.date_time(name)`, `Table.time(name)`, `Table.timestamp(name)` | A date, a time, or both. |
| `Table.binary(name)` | Binary data. |
| `Table.uuid(name)`, `Table.ulid(name)` | A UUID or a ULID. |
| `Table.foreign_id(name)` | A big integer for a [foreign key](#foreign-key-constraints). |
| `Table.remember_token()` | The nullable `remember_token` column. |
| `Table.timestamps()` | The `created_at` and `updated_at` columns. |
| `Table.soft_deletes()` | The nullable `deleted_at` column. |

<a name="column-modifiers"></a>
### Column Modifiers

A modifier is a function `Table -> Table`. Chain it on the item:

```roc
Table.string("ip_address").length(45).nullable()
```

| Modifier | Effect |
| --- | --- |
| `.nullable()` | The column can hold null. |
| `.length(n)` | The length of a `string`, `char`, or `binary` column. `n` is a `U64`. |
| `.unsigned()` | The integer column is unsigned. |
| `.use_current()` | The date, time, or timestamp column defaults to the current time. |

The host applies the modifiers in list order. The type check does not know which modifier fits which item. When `migrate` runs, the host rejects an unknown modifier or a modifier in the wrong place, with a message that names the migration and the table. The framework rejects a modifier on the wrong column type, such as `.length(45)` on an `integer` column, with a message that names the migration and the column.

<a name="indexes"></a>
## Indexes

Three modifiers add an index on the column:

| Modifier | Index |
| --- | --- |
| `.primary()` | A primary key. |
| `.unique()` | A unique index. |
| `.index()` | A plain index. |

```roc
Table.string("id").primary(),
Table.string("email").unique(),
Table.timestamp("last_activity").index(),
```

<a name="foreign-key-constraints"></a>
## Foreign Key Constraints

`constrained` adds a foreign key from a `foreign_id` column to the `id` of another table. It takes the table from the column name, as Laravel does: it removes `_id` and makes the plural. `cascade_on_delete` deletes the row when the row that it references is deleted:

```roc
Table.foreign_id("user_id").constrained().cascade_on_delete(),
```

This column references `users.id`, and the database deletes a note when its user is deleted.

The order of the modifiers is important. Column modifiers, such as `nullable`, come before `constrained`. Key modifiers, such as `cascade_on_delete`, come after it:

```roc
Table.foreign_id("user_id").nullable().constrained(),
```

Each of these orders fails the migration with a message that names the modifier:

- `cascade_on_delete` before `constrained`, or with no `constrained`.
- A column modifier after `constrained`.
- `constrained` on an item that is not `foreign_id`.

<a name="limitations"></a>
## Limitations

The items and modifiers on this page are the full set. These Laravel features are not supported: `references(table)`, the other on-delete and on-update actions, `drop_foreign`, foreign keys with more than one column, dropping or renaming a column, and a migration that runs queries.
