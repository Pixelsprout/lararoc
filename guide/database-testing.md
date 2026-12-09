# Database Testing

- [Introduction](#introduction)
    - [Resetting the Database After Each Test](#resetting-the-database-after-each-test)
- [Model Factories](#model-factories)
- [Available Assertions](#available-assertions)
    - [assert_database_has!](#assert-database-has)
    - [assert_database_missing!](#assert-database-missing)
    - [assert_database_count!](#assert-database-count)
    - [expects_database_query_count!](#expects-database-query-count)
    - [Matching Column Values](#matching-column-values)
- [Time Travel](#time-travel)
- [Transactions in Tests](#transactions-in-tests)
- [Testing on PostgreSQL or MySQL](#testing-on-postgresql-or-mysql)

<a name="introduction"></a>
## Introduction

Feature tests run against a real test database. A test can create rows with a [factory](factories.md), send requests, and then check the rows with the database assertions. To write and run your first feature test, start with the [testing documentation](testing.md).

<a name="resetting-the-database-after-each-test"></a>
### Resetting the Database After Each Test

Each feature test gets a new application and a migrated test database, so it starts with empty tables. When the test ends, the [host](installation.md#meet-lararoc) discards its changes, so a row that one test creates is gone by the next test:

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

If you change a migration, the host rebuilds the test database on the next run.

<a name="model-factories"></a>
## Model Factories

A test body can call any model verb, so it can create rows with a factory before it sends a request. `create!` returns the model, and `count(n).create!()` returns a list of models:

```roc
user = User.factory().create!()?
_ = Note.factory_for(user).count(20).create!()?
_ = Note.factory().count(3).create!()?
```

`.state` changes the definition's fields before the model is created:

```roc
_ = User.factory().state(|fields| { ..fields, email: "ada@example.com" }).create!()?
```

To send a request as that user, pass the created model to `.acting_as`, which the [HTTP tests documentation](http-tests.md#authentication) covers. For how a model defines its factory, see the [factories documentation](factories.md).

<a name="available-assertions"></a>
## Available Assertions

Each database assertion checks one table in the test database. If it fails, it records the failure and returns `{}` instead of stopping the test, so call it as a statement in the test body.

<a name="assert-database-has"></a>
### assert_database_has!

`Test.assert_database_has!(table, columns)` fails when no row in the table has those column values:

```roc
Test.assert_database_has!("notes", { user_id: user.id, title: "Groceries", body: "Milk" })
```

<a name="assert-database-missing"></a>
### assert_database_missing!

`Test.assert_database_missing!(table, columns)` fails when any row in the table has those column values:

```roc
Test.assert_database_missing!("notes", { id: note.id })
```

<a name="assert-database-count"></a>
### assert_database_count!

`Test.assert_database_count!(table, count)` fails when the table has a different number of rows:

```roc
Test.assert_database_count!("notes", 0)
```

<a name="expects-database-query-count"></a>
### expects_database_query_count!

`Test.expects_database_query_count!(count)` counts every database query from the call to the end of the test, and the test fails if the count differs. Call it after the factories, so it counts only what the requests do:

```roc
user = User.factory().create!()?
note = Note.factory_for(user).create!()?
Test.expects_database_query_count!(4)
_ = Test.put("/notes/${note.id.to_str()}")
	.acting_as(user)
	.form({ title: "Renamed", body: "New body" })
	.send!()
```

The count includes every query that the framework runs for a request. Here the route validates an [input type](validation.md#authorizing-the-input) whose `authorize!` finds the note, and then the handler finds it again. So the four queries are the guard loading the user, `request.model!` finding the note once for both calls, and `note.update!` writing the row and reading it back.

<a name="matching-column-values"></a>
### Matching Column Values

`columns` is any record that JSON can encode. Each field is a column and its value, and a row matches when it has all of them. A number matches the same number, so `1` matches `1.0`.

To match SQL `NULL`, annotate a `Nullable` value as `Null`, because a bare `Null` with no annotation has no type and the compiler rejects it:

```roc
user = User.factory().create!()?
_ = Test.post("/notes").acting_as(user).form({ title: "Only a title", body: "" }).send!()
none : Nullable(Str)
none = Null
Test.assert_database_has!("notes", { title: "Only a title", body: none })
```

<a name="time-travel"></a>
## Time Travel

`Test.travel!` moves the application's clock forward and freezes it there until the test ends. It accepts `Seconds(n)`, `Minutes(n)`, `Hours(n)`, or `Days(n)`, where `n` is a `U64`:

```roc
Test.travel!(Days(1))
```

`Timestamp.now!` reads this clock, and so does `create!` when it sets a row's timestamps.

Since the first travel freezes the clock, rows that you create after it all get the same timestamps. To give two rows timestamps exactly one second apart, travel again before each create:

```roc
Test.travel!(Seconds(1))
older = Note.factory_for(user).create!()?
Test.travel!(Seconds(1))
newer = Note.factory_for(user).create!()?
```

This lets a test check an order by date, such as that the newest note is the first item in the index:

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

A test body can call `DB.transaction!`, for example to check that a rollback discards the writes a [listener](events.md#listeners-and-database-transactions) made.

> [!WARNING]
> Do not send a request from inside `DB.transaction!` in a test body. The test database has one connection, so the request waits and then fails.

<a name="testing-on-postgresql-or-mysql"></a>
## Testing on PostgreSQL or MySQL

`.env.testing` selects the test database, which is SQLite in a new application. To run the tests on PostgreSQL or MySQL, set both `DB_CONNECTION` and a `DATABASE_URL` for that database in the process environment. You need both, because `DATABASE_URL` sets the default connection whatever its name:

```shell
DB_CONNECTION=postgres DATABASE_URL=postgres://postgres@127.0.0.1/laravel roc main.roc test
DB_CONNECTION=mysql DATABASE_URL=mysql://root@127.0.0.1:3306/laravel roc main.roc test
```

The framework makes numbered copies of the database for the tests, such as `laravel_1` for the database `laravel`.
