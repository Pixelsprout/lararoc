# A factory lives in its model, and the app has one seeder

Laravel gives a model a factory class with a fluent chain, and a tree of named seeder classes. The platform type `Factory(model, fields)` gives the chain: `User.factory().state(User.unverified).count(10).create!()`. The factory is in `models/User.roc`, because Roc has no circular imports: a factory in its own file imports `User`, and then `User.factory()` cannot exist. `User.factory()` is the call that PHP Laravel and the Rust port share. The definition is an effectful function that returns the fillable record of `create!`, and fake values are hosted effects in the module `Fake`. The app has one seeder, `DatabaseSeeder.run!` in `database/seeders/DatabaseSeeder.roc`, which the Application names in its `seeder` field. We chose one seeder because the seeder registry of `laravel-rust` reads only compile-time `inventory` records with a static name; the host can submit one fixed record, and then `db:seed`, `migrate --seed`, and the seeding transaction are the framework's own.

## Considered options

- **A factory in `database/factories/UserFactory.roc`.** The PHP Laravel place. Rejected: the call becomes `UserFactory.new()`, which neither port has.
- **Plain Roc with no platform type.** `User.create!({ ..User.definition!()?, name: "Test User" })`. Rejected as the taught form: the chain is the part of a factory that feels like Laravel. It stays legal.
- **A direct `.unverified()` on the chain.** Rejected: it needs a wrapper type in each model with forwarding entries for `state`, `count`, and `create!`.
- **A pure seeded generator in Roc for fake values.** Rejected: the app must pass the generator through each call.
- **A `seeders` list of named seeders.** Rejected: the host cannot give an `inventory` record a name from Roc, so `db:seed <name>` cannot find one.
- **Seeding as a Roc command.** Rejected: `migrate --seed` looks up the seeder in the framework registry and would find none.

## Consequences

- A model that has a factory gains `factory = |{}| Factory.new(definition!, User.create!)`, `definition!`, and one pure function per state.
- An override and a named state are one mechanism: a pure function on the fillable record, given to `.state`. An override reads `.state(|user| { ..user, name: "Test User" })`.
- A wrong field in a definition or a state is a compile error, by the same check as `create!`.
- `.create!()` returns one model. `.count(10).create!()` returns a list.
- `Fake` has `name!`, `email!`, `unique_email!`, `sentence!`, and `paragraph!`. `sentence!` and `paragraph!` use the ranges of the framework `Faker`: 4 to 10 words, and 3 to 6 sentences. The host draws the values with the `fake` crate and keeps the unique history, because the framework `Faker` has no public constructor. `unique_email!` replaces the chain `fake.unique().email()`.
- `Timestamp.now!()` gives the current time and cannot fail.
- `Hash.make!` in a definition runs bcrypt for each row.
- A second seeder is a plain Roc function that `run!` calls. `db:seed <name>` and the rule that each seeder runs one time in a run do not exist for an app.
- The host enters Roc for the seeder inline on the seeding task, so each `create!` joins the seeding transaction and an `Err` from `run!` rolls back every row. A run through a real host on sqlite proved it; see `prototype/seeder/README.md`.
- The model states its fillable record one time, as `Fillable`, for the `create!` entry, `factory`, `definition!`, and each state.
- The host depends on the hidden items `__Seeder` and `__seed`, and on the `inventory` crate.
- The risk of the hidden API is low while the host pins `laravel-rust` to `=0.1.6`.
