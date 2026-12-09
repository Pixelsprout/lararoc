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

A factory creates rows of one model filled with fake data, for the [seeder](seeding.md) or a [test](database-testing.md). You set it up as a chain that ends with `create!`:

```roc
users = User.factory().state(User.unverified).count(10).create!()?
```

You write the factory inside its model, not in a `database/factories` directory as in Laravel, because Roc has no circular imports. A factory in its own file would import `User`, so `User` couldn't import the factory back to offer `User.factory()`.

<a name="defining-factories"></a>
## Defining Factories

To give a model a factory, add two entries to its method block: `factory` and `definition!`. Here is the notes app's `User` model:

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

`Factory.new` accepts a definition and the model's `create!` verb:

```roc
Factory.new : (() => Try(fields, Laravel.Error)), (fields => Try(model, Laravel.Error)) -> Factory(model, fields)
```

`factory` is a zero-argument function, not a constant.

<a name="the-definition"></a>
### The Definition

The definition gives the default value of each fillable column. It returns the model's `Fillable` record, so a wrong or missing field is a compile error, just as it is when you call `create!`. The definition is an effect, because each fake value is a hosted effect.

> [!NOTE]
> If a definition calls `Hash.make!`, it runs bcrypt for each row, and bcrypt is slow by design. So outside a test, a seeder that makes many users takes a while.

<a name="fake-values"></a>
### Fake Values

The `Fake` module returns random but plausible values, which the [host](installation.md#meet-lararoc) draws:

| Function | Value |
| --- | --- |
| `Fake.name!()` | A person's name. |
| `Fake.email!()` | An email address. |
| `Fake.unique_email!()` | An email address that the host has not returned before in this process. |
| `Fake.sentence!()` | 4 to 10 lorem words that end with a full stop. |
| `Fake.paragraph!()` | 3 to 6 lorem sentences, one on each line. |

Each function returns a `Str` and can't fail.

<a name="factory-states"></a>
### Factory States

A state is a pure function that changes the fields the definition returns. Write it in the model, as a function from `Fillable` to `Fillable`:

```roc
unverified : Fillable -> Fillable
unverified = |user| { ..user, email_verified_at: Null }
```

Give it to `.state`:

```roc
user = User.factory().state(User.unverified).create!()?
```

You can chain several `.state` steps, and the factory applies them in order, after the definition and before `create!`.

<a name="creating-models-using-factories"></a>
## Creating Models Using Factories

`create!` inserts one row and returns the model:

```roc
user = User.factory().create!()?
```

<a name="creating-many-models"></a>
### Creating Many Models

`count` sets the number of rows, and `create!` then returns a list:

```roc
users = User.factory().count(3).create!()?
```

`count` accepts a `U64` and returns a `FactoryMany`, which has no `.state`, so call `count` after the last `.state` step.

<a name="overriding-attributes"></a>
### Overriding Attributes

To set a column for one call, pass `.state` a function inline. An override is a state without a name:

```roc
user = User.factory()
	.state(|fields| { ..fields, name: "Test User", email: "test@example.com" })
	.create!()?
```

<a name="factories-for-related-models"></a>
## Factories for Related Models

Relationships between models aren't supported yet, so to create rows that belong to a parent, write a second factory function that accepts the parent model. The notes app gives `Note` two factories:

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
> The test name seeds the fake values, so a test gets the same values on every run. `unique_email!` only avoids repeats within one test.

For the database that tests run against, see the [database testing documentation](database-testing.md).
