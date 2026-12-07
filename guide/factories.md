# Factories

- [Introduction](#introduction)
- [Defining Factories](#defining-factories)
    - [The Definition](#the-definition)
    - [Fake Values](#fake-values)
    - [Factory States](#factory-states)
- [Creating Models Using Factories](#creating-models-using-factories)
    - [Creating Many Models](#creating-many-models)
    - [Overriding Attributes](#overriding-attributes)
- [Factories for Related Models](#factories-for-related-models)
- [Factories in Tests](#factories-in-tests)

<a name="introduction"></a>
## Introduction

A factory makes rows of one model with fake data, for the [seeder](seeding.md) or a [test](database-testing.md). The chain reads as it does in Laravel:

```roc
users = User.factory().state(User.unverified).count(10).create!()?
```

Laravel puts a factory class in `database/factories`. In laravel-roc, the factory lives in its model. Roc has no circular imports, so a factory in its own file that imports `User` would stop `User.factory()` from existing.

<a name="defining-factories"></a>
## Defining Factories

A model gets a factory with two entries in its method block: `factory` and `definition!`. This is the `User` model of the notes app:

```roc
import pf.Factory
import pf.Fake
import pf.Hash
import pf.Laravel
import pf.Model
import pf.Nullable
import pf.PasswordHash
import pf.RememberToken
import pf.Timestamp

User := {
	id : I64,
	name : Str,
	email : Str,
	email_verified_at : Nullable(Timestamp),
	password : PasswordHash,
	remember_token : Nullable(RememberToken),
	created_at : Timestamp,
	updated_at : Timestamp,
}.{
	parser_for : _
	table = || "users"

	Fillable : {
		name : Str,
		email : Str,
		email_verified_at : Nullable(Timestamp),
		password : PasswordHash,
	}

	create! : Model.Create(User, Fillable)
	create! = Model.create!

	factory : () -> Factory(User, Fillable)
	factory = || Factory.new(definition!, User.create!)

	definition! : () => Try(Fillable, Laravel.Error)
	definition! = || Ok({
		name: Fake.name!(),
		email: Fake.unique_email!(),
		email_verified_at: Value(Timestamp.now!()),
		password: Hash.make!("password")?,
	})
}
```

`Factory.new` joins a definition to the `create!` verb of the model:

```roc
Factory.new : (() => Try(fields, Laravel.Error)), (fields => Try(model, Laravel.Error)) -> Factory(model, fields)
```

`factory` is a zero-argument function, not a constant, because a constant whose type has a type variable is rejected in Roc 0.1.0.

<a name="the-definition"></a>
### The Definition

The definition gives the default value of each fillable column. It returns the `Fillable` record of the model, so a wrong or missing field is a compile error, by the same check as `create!`. The definition is an effect, because each fake value is a hosted effect.

> [!NOTE]
> `Hash.make!` in a definition runs bcrypt for each row. Outside a test, that takes about 170 ms per row.

<a name="fake-values"></a>
### Fake Values

The `Fake` module gives random but plausible values. The host draws each value:

| Function | Value |
| --- | --- |
| `Fake.name!()` | A person's name. |
| `Fake.email!()` | An email address. |
| `Fake.unique_email!()` | An email address that the host has not returned before in this process. |
| `Fake.sentence!()` | 4 to 10 lorem words that end with a full stop. |
| `Fake.paragraph!()` | 3 to 6 lorem sentences, one on each line. |

Each function returns a `Str` and cannot fail. The ranges of `sentence!` and `paragraph!` are those of the framework `Faker`. `unique_email!` replaces Laravel's `fake()->unique()->email()`.

<a name="factory-states"></a>
### Factory States

A state is a pure function that changes the result of the definition. Write it in the model as a function on the `Fillable` record:

```roc
unverified : Fillable -> Fillable
unverified = |user| { ..user, email_verified_at: Null }
```

Give it to `.state`:

```roc
user = User.factory().state(User.unverified).create!()?
```

Each `.state` step adds to the earlier steps. The factory applies the states in order, after the definition and before `create!`.

<a name="creating-models-using-factories"></a>
## Creating Models Using Factories

`create!` runs the definition, applies the states, and inserts one row. It returns the model:

```roc
user = User.factory().create!()?
```

<a name="creating-many-models"></a>
### Creating Many Models

`count` sets the number of rows. `create!` then returns a list:

```roc
users = User.factory().count(3).create!()?
```

`count` takes a `U64`. Call `count` after the last `.state` step.

<a name="overriding-attributes"></a>
### Overriding Attributes

An override and a named state are one mechanism. To set a column for one call, give `.state` a function that changes the record:

```roc
user = User.factory()
	.state(|fields| { ..fields, name: "Test User", email: "test@example.com" })
	.create!()?
```

<a name="factories-for-related-models"></a>
## Factories for Related Models

The platform has no relationships, so there is no `for` or `has` step. Write a second factory function that takes the parent model. The notes app gives `Note` two factories:

```roc
## Each note gets a new owner.
factory : () -> Factory(Note, Fillable)
factory = || Factory.new(|| definition!(User.factory().create!()?), Note.create!)

## Each note belongs to the user, as Laravel `Note::factory()->for($user)`.
factory_for : User -> Factory(Note, Fillable)
factory_for = |owner| Factory.new(|| definition!(owner), Note.create!)

definition! : User => Try(Fillable, Laravel.Error)
definition! = |owner| Ok({
	user_id: owner.id,
	title: Fake.sentence!(),
	body: Value(Fake.paragraph!()),
})
```

```roc
user = User.factory().create!()?
notes = Note.factory_for(user).count(30).create!()?
```

<a name="factories-in-tests"></a>
## Factories in Tests

A feature test uses the same factories:

```roc
count_creates_a_list : Test
count_creates_a_list = Test.new("count creates a list of models", |{}| {
	users = User.factory().count(3).create!()?
	if users.len() == 3 {
		Ok({})
	} else {
		Err(Framework(Laravel.Failure.from_message("count(3) gave ${users.len().to_str()} models")))
	}
})
```

> [!NOTE]
> The test name is the seed of the fake values, so a test gets the same fake values on each run. The `unique_email!` history lasts for one process.

The [database testing documentation](database-testing.md) describes the test database.
