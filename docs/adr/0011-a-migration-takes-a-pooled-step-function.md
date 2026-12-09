# A migration takes a pooled step function, registered through hidden API

`laravel-rust` holds each migration as a `&'static str` name and a `Step`, which is a plain `fn` pointer; the only constructors are the hidden items that the `migrations!` macro expands to. A Roc app supplies its migrations as data at run time. In the host, each Roc migration takes one slot from a fixed pool of const generic step functions (`step::<N>`), and the host registers the slots through `Migrations::__new` and `__Migration::__new`. Each step replays migration `N` from a table that the host fills before `configure()`. We chose this because the framework then owns everything else: `migrate`, `migrate:fresh`, `migrate:status`, the `migrations` table, batches, the transaction around each migration, and the test database refresh. A check against `laravel-rust` 0.1.6 ran all of these (`prototype/migration-registration/`).

## Considered options

- **A host migrator.** The host skips `with_migrations`, runs the Roc migrations itself, and replaces the `migrate*` commands. Rejected: `Migrator` accepts only `Step` function pointers, so the host must copy it and about 550 lines of commands; the copy needs more hidden API (`db::schema::transaction` is private, `drop_all` is hidden); and the test database refresh reads the registered migrations, so it finds none.

## Consequences

- The host depends on four hidden items: `Migrations::__new`, `__Migration::__new`, `__Step`, and `__StepFuture`. The host pins `laravel-rust` to `=0.1.6`, so a change can only arrive with a deliberate version change. The items are the contract between the framework and its own macro crate.
- An app has a maximum number of migrations, fixed when the platform is built. The first value is 1,024. The Application check reports an app that has more.
- The framework sorts by name and stops the start on a name that occurs twice. The host passes the list in app order and adds no check.
- The host owns the migration table as a `static`, so each name is `&'static str` with no leak.
- One pool serves all bodies. A slot with the `Cache.tables` or `Queue.tables` body calls the `migrate` function of `laravel::cache::tables!()` or `laravel::queue::tables!()`, under the name that the app gave.
- The `build` argument of `Migrations::__new` is a hash of the migration data, so the framework rebuilds a test database when a migration changes.
- Every step is `Step::Transaction`. A failed migration rolls back and writes no row.
- `make:migration` writes a `.rs` file that a Roc app does not read. The host replaces it with a command that writes the Roc migration module and adds it to `all` in `Migrations.roc`.
