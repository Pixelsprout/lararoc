# Database Testing

- [Introduction](#introduction)
    - [Resetting the Database After Each Test](#resetting-the-database-after-each-test)
- [Model Factories](#model-factories)
- [Available Assertions](#available-assertions)
    - [assert_database_has!](#assert-database-has)
    - [assert_database_missing!](#assert-database-missing)
    - [assert_database_count!](#assert-database-count)
    - [Matching Column Values](#matching-column-values)
- [Time Travel](#time-travel)
- [Transactions in Tests](#transactions-in-tests)
- [Testing on PostgreSQL or MySQL](#testing-on-postgresql-or-mysql)

<a name="introduction"></a>
## Introduction

A feature test runs against a real test database. The test can create rows with a [factory](factories.md), send requests, and then check the rows with the database assertions. The [testing documentation](testing.md) describes how to write and run a feature test.

<a name="resetting-the-database-after-each-test"></a>
### Resetting the Database After Each Test

Each feature test gets a new application and a migrated test database. The test starts with empty tables, and the host discards the changes of the test when it ends. You do not add a trait or a reset step, as the `RefreshDatabase` trait does in Laravel.

A row that one test creates is not in the next test:

```roc
count_creates_a_list : Test
count_creates_a_list = Test.new("count creates a list of models", |{}| {
	_ = User.factory().count(3).create!()?
	Test.assert_database_count!("users", 3)
	Ok({})
})

the_next_test_sees_no_row : Test
the_next_test_sees_no_row = Test.new("the next test sees no row", |{}| {
	Test.assert_database_count!("users", 0)
	Ok({})
})
```

If you change a migration, the host builds the test database again on the next run.

<a name="model-factories"></a>
## Model Factories

A test body can call any model verb, so it can create rows with a factory before it sends a request. `create!` returns the model, and `count(n).create!()` returns a list of models:

```roc
user = User.factory().create!()?
_ = Note.factory_for(user).count(20).create!()?
_ = Note.factory().count(3).create!()?
```

`.state` changes the fields of the definition before the create:

```roc
_ = User.factory().state(|fields| { ..fields, email: "ada@example.com" }).create!()?
```

Pass the created model to `.acting_as` to send a request as that user. The [HTTP tests documentation](http-tests.md#authentication) describes it. The [factories documentation](factories.md) describes how a model states its factory.

<a name="available-assertions"></a>
## Available Assertions

Each database assertion checks one table of the test database. A failed assertion records a failure and returns `{}`, so the test continues. Call it as a statement in the test body.

<a name="assert-database-has"></a>
### assert_database_has!

`Test.assert_database_has!(table, columns)` fails when no row of the table has the column values:

```roc
Test.assert_database_has!("notes", { user_id: user.id, title: "Groceries", body: "Milk" })
```

<a name="assert-database-missing"></a>
### assert_database_missing!

`Test.assert_database_missing!(table, columns)` fails when a row of the table has the column values:

```roc
Test.assert_database_missing!("notes", { id: note.id })
```

<a name="assert-database-count"></a>
### assert_database_count!

`Test.assert_database_count!(table, count)` fails when the table has another number of rows:

```roc
Test.assert_database_count!("notes", 0)
```

<a name="matching-column-values"></a>
### Matching Column Values

`columns` is any record that JSON can encode. Each field names a column, and a row matches when it has every value. A number matches the same number, so `1` matches `1.0`.

To match SQL `NULL`, annotate a `Nullable` value as `Null`:

```roc
user = User.factory().create!()?
_ = Test.post("/notes").acting_as(user).form({ title: "Only a title", body: "" }).send!()
none : Nullable(Str)
none = Null
Test.assert_database_has!("notes", { title: "Only a title", body: none })
```

A bare `Null` with no annotation has no type, and the compiler rejects it.

<a name="time-travel"></a>
## Time Travel

`Test.travel!` moves the clock of the application forward and stops it there until the test ends. The amount is `Seconds(n)`, `Minutes(n)`, `Hours(n)`, or `Days(n)`, with a `U64`:

```roc
Test.travel!(Days(1))
```

`Timestamp.now!` and the timestamps of a create read this clock.

The first travel stops the clock. To give two rows timestamps exactly one second apart, travel before each create:

```roc
Test.travel!(Seconds(1))
older = Note.factory_for(user).create!()?
Test.travel!(Seconds(1))
newer = Note.factory_for(user).create!()?
```

A test can use this to check an order by date. Here the newest note is the first item of the index:

```roc
user = User.factory().create!()?
_ = Note.factory_for(user).count(20).create!()?
Test.travel!(Seconds(1))
newest = Note.factory_for(user).state(|n| { ..n, title: "Newest" }).create!()?
_ = Test.request("/notes")
	.acting_as(user)
	.send!()
	.assert_inertia!(|page| page.equals("notes.data.0.id", newest.id))
```

<a name="transactions-in-tests"></a>
## Transactions in Tests

A test body can call `DB.transaction!`, for example to check that a rollback discards the writes of a [listener](events.md#listeners-and-database-transactions).

> [!WARNING]
> Do not send a request from inside `DB.transaction!` in a test body. The test database has one connection, so the request waits and then fails.

<a name="testing-on-postgresql-or-mysql"></a>
## Testing on PostgreSQL or MySQL

`.env.testing` selects the test database. To run the tests on PostgreSQL or MySQL, set `DB_CONNECTION` and a `DATABASE_URL` for that database in the process environment. `.env.testing` sets a SQLite `DATABASE_URL`, and `DATABASE_URL` sets the default connection whatever its name:

```shell
DB_CONNECTION=postgres DATABASE_URL=postgres://postgres@127.0.0.1/laravel roc main.roc test
DB_CONNECTION=mysql DATABASE_URL=mysql://root@127.0.0.1:3306/laravel roc main.roc test
```

The framework makes numbered copies of the database for the tests, such as `laravel_1` for the database `laravel`.
