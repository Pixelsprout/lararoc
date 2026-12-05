# A migration is pure schema data

Laravel writes a migration as a body: PHP has `up()`, and `laravel-rust` has `async fn migrate(tx)`, which can also run queries. A Roc app instead writes a migration as a pure value, `Migration.new(name, [Schema.create("users", [Table.id(), Table.string("email").unique()])])`, and the host replays the schema operations inside the transaction. Roc does not run during `migrate`. We chose this because `example-app` has schema operations only, because `expect` can test a pure migration, because it is the same form as `Config.Database`, and because a migration with queries needs a query surface that is not decided.

## Considered options

- **An effectful body**, `migrate! : {} => Try({}, Error)` that calls `Schema.create!(..)?`. The Rust port's shape. Rejected for now: no app in scope needs a query in a migration, and a query inside a transaction body on the Roc thread is not proven.
- **Both forms from the start.** Rejected: two forms for one job before a need exists.
- **One type for each column kind**, so that the compiler rejects `Table.timestamps().length(45)`. Rejected: a Roc list holds one type, and the table is a list.

## Consequences

- `Migration` is opaque. A later `Migration.run(name, migrate!)` can add the effectful form with no change to an existing file.
- A migration cannot insert or change rows. A seeder or a command does that work.
- Every item of a table list has the type `Table`, and every modifier is `Table -> Table`. The framework rejects a wrong modifier when `migrate` runs.
- Roc cannot read a module name, so each migration holds its name as a string, and `database/migrations/Migrations.roc` lists every migration. A migration that is not in the list does not run, and no check can find it.
- The host runs migrations in name order, not in list order.
- Migrations are forward-only, as in both ports.
