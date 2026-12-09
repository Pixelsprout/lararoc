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

A migration is a named list of schema operations that changes the database once. It holds data, not code: the [host](installation.md#meet-lararoc) replays the schema operations inside a transaction, and Roc doesn't run during `migrate`. That means a migration can't insert or change rows, so use the [seeder](seeding.md) or a [command](console.md) for that.

<a name="generating-migrations"></a>
## Generating Migrations

Use the `make:migration` command to generate a migration:

```shell
roc main.roc make:migration create_posts_table
```

The command writes a file in `database/migrations` named `M`, the current UTC time, and the migration name, so your migrations run in the order you create them. It also adds the migration to `Migrations.roc`, so it runs the next time you migrate.

`make:migration` reads the table from the migration name. `create_posts_table` or `create_posts` starts a new `posts` table with an `id` and timestamps. `add_slug_to_posts_table` starts a `Schema.table("posts", [])` block that changes the table, because the word after the last `_to_`, `_from_`, or `_in_` is the table. If the name has no table in it, the migration starts empty, but you can always name the table yourself with `--create=posts` or `--table=posts`.

For `create_posts_table`, the command writes:

```roc
import pf.Migration
import pf.Schema
import pf.Table

M2026_12_09_101500_create_posts_table := [].{
	migration : Migration
	migration = Migration.new("2026_12_09_101500_create_posts_table", [
		Schema.create("posts", [
			Table.id(),
			Table.timestamps(),
		]),
	])
}
```

The migration name appears twice. The module name starts with `M` because a Roc module name can't start with a digit, and since Roc can't read a module's name, the migration holds it again as a string, without the `M`. If you rename a migration, change both.

<a name="registering-migrations"></a>
### Registering Migrations

`database/migrations/Migrations.roc` lists every migration in `all`, and `make:migration` adds each new one to the end:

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
> If a migration isn't in `all`, it doesn't run, and no check warns you. So if you write or rename a migration by hand, update the list yourself. If `Migrations.roc` is missing, or `all` holds anything but `<Module>.migration` entries, `make:migration` writes the file but leaves the list alone, and prints the `import` line and the entry for you to add.

The [Application check](structure.md#the-application-check) fails if a migration has an empty name or two migrations share a name, and the error message gives each one's position in `all`, such as `migration 1` and `migration 3`. An application can have at most 1,024 migrations.

> [!NOTE]
> The framework needs a separate Rust function for each migration, so the host compiles a fixed pool of 1,024 of them. Raising the limit means building the host with a larger pool.

<a name="migration-structure"></a>
## Migration Structure

`Migration.new` accepts the migration name and a list of schema operations:

```roc
Migration.new : Str, List(Schema) -> Migration
```

A schema operation is one change to the database structure, such as creating a table. A migration can hold more than one, and in the notes app the users migration creates two tables:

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

Each migration runs in its own transaction, so if it fails, its changes roll back and no row reaches the `migrations` table.

<a name="running-migrations"></a>
## Running Migrations

The migration commands come with the framework, which records each migration it runs, and its batch, in the `migrations` table:

```shell
roc main.roc migrate
roc main.roc migrate:status
```

The host runs the migrations in name order, not in list order, and a second `migrate` runs only the ones that haven't run yet. Migrations are forward-only, so there is no `migrate:rollback`.

To run a command on a connection other than the default, pass `--database`. See [running commands on a connection](database.md#running-commands-on-a-connection).

`schema:dump` writes the database schema to a file. Its `--prune` option deletes Rust migration files, which a lararoc application doesn't have, so `schema:dump --prune` exits with an error instead.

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

If `APP_ENV` is `production`, `migrate` and `migrate:fresh` ask you to confirm. Pass `--force` to run them without asking:

```shell
roc main.roc migrate --force
```

<a name="tables"></a>
## Tables

<a name="creating-tables"></a>
### Creating Tables

`Schema.create` accepts a table name and a list of table items. A table item is a column, a column group, or an index:

```roc
Schema.create("notes", [
	Table.id(),
	Table.string("title"),
	Table.timestamps(),
])
```

Every item in the list has the type `Table`, so an item with no arguments still needs its parentheses: `Table.id()`, `Table.timestamps()`, `Table.remember_token()`, and `Table.soft_deletes()`.

<a name="updating-tables"></a>
### Updating Tables

`Schema.table` changes a table that already exists, and its list holds the new items:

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

The database cache store and the database queue need their own tables, and `Cache.tables` and `Queue.tables` list them. Each has the type `List(Schema)`, so a migration can use one as its whole list:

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

A modifier is a function `Table -> Table`, so you chain it on the item:

```roc
Table.string("ip_address").length(45).nullable()
```

| Modifier | Effect |
| --- | --- |
| `.nullable()` | The column can hold null. |
| `.length(n)` | The length of a `string`, `char`, or `binary` column. `n` is a `U64`. |
| `.unsigned()` | The integer column is unsigned. |
| `.use_current()` | The date, time, or timestamp column defaults to the current time. |

The host applies the modifiers in the order you chain them. The type check can't tell which modifier fits which item, so `migrate` checks that when it runs. If a modifier is unknown or in the wrong place, the host rejects it, and the error message says which migration and table it's in. If a modifier doesn't fit the column type, such as `.length(45)` on an `integer` column, the framework rejects it, and the error message says which migration and column it's on.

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

`constrained` adds a foreign key from a `foreign_id` column to the `id` of another table. It reads the table from the column name by dropping `_id` and making the rest plural, so `user_id` points at `users`. With `cascade_on_delete`, the database also deletes the row whenever the row it points at is deleted:

```roc
Table.foreign_id("user_id").constrained().cascade_on_delete(),
```

In the notes app, this column is on `notes`, so when a user is deleted, the database deletes their notes too.

The order of the modifiers matters: column modifiers, such as `nullable`, come before `constrained`, and key modifiers, such as `cascade_on_delete`, come after it:

```roc
Table.foreign_id("user_id").nullable().constrained(),
```

Each of these orders fails the migration, and the error message says which modifier is out of place:

- `cascade_on_delete` before `constrained`, or with no `constrained`.
- A column modifier after `constrained`.
- `constrained` on an item that is not `foreign_id`.

<a name="limitations"></a>
## Limitations

The items and modifiers on this page are the full set. These Laravel features aren't supported yet: `references(table)`, the other on-delete and on-update actions, `drop_foreign`, foreign keys with more than one column, dropping or renaming a column, and a migration that runs queries.
