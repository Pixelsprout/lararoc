# Models

- [Introduction](#introduction)
- [Defining Models](#defining-models)
    - [Table Names](#table-names)
    - [Primary Keys](#primary-keys)
    - [Column Types](#column-types)
    - [Nullable Columns](#nullable-columns)
    - [Timestamps](#timestamps)
- [Model Verbs](#model-verbs)
    - [Forwarding Entries](#forwarding-entries)
    - [Retrieving Single Models](#retrieving-single-models)
    - [Inserting Models](#inserting-models)
    - [Updating Models](#updating-models)
    - [Deleting Models](#deleting-models)
- [Models as Props](#models-as-props)
    - [Hidden Columns](#hidden-columns)
    - [The Derive Lines](#the-derive-lines)

<a name="introduction"></a>
## Introduction

A model is a type in the application that describes one row of one database table, such as `Note` for the `notes` table. Laravel calls this an Eloquent model. In lararoc, a model is a nominal record that states its table. It reads and writes rows through model verbs, such as `create!` and `find_or_fail!`.

Models live in the `models` directory. Each model is one file, such as `models/Note.roc`. To read many rows, start a [query chain](queries.md) on the model.

> [!NOTE]
> Relationships, model events, accessors, mutators, and soft delete scopes aren't supported yet. A model holds the foreign key column, such as `user_id`, and the application queries the other model with it.

<a name="defining-models"></a>
## Defining Models

This is the `Note` model of the notes app, abridged. The full model also has a `to_prop` method, which [Models as Props](#models-as-props) describes, and the factory functions:

```roc
import pf.Model
import pf.Nullable
import pf.Timestamp

Note := {
	id : I64,
	user_id : I64,
	title : Str,
	body : Nullable(Str),
	created_at : Timestamp,
	updated_at : Timestamp,
}.{
	parser_for : _
	table = || "notes"

	Fillable : { user_id : I64, title : Str, body : Nullable(Str) }

	create! : Model.Create(Note, Fillable)
	create! = Model.create!

	find_or_fail! : Model.FindOrFail(Note)
	find_or_fail! = Model.find_or_fail!

	query : Model.Query(Note)
	query = Model.query

	update! : Model.Update(Note, { title : Str, body : Nullable(Str) })
	update! = Model.update!

	delete! : Model.Delete(Note)
	delete! = Model.delete!

	id = |note| note.id
}
```

The record lists the columns. The method block after `.{` holds two fixed entries and then the model verbs:

- `parser_for : _` asks the compiler for the function that reads a `Note` from a row. Roc doesn't write this function for a nominal type unless you ask, as the [Roc language reference](https://github.com/roc-lang/roc/blob/0.1.0/docs/langref/parsers.md#nominal-types) explains.
- `table = || "notes"` states the table.

You don't register models anywhere. Because each model states its own table, any file that imports it can call its model verbs or start a query chain on it.

<a name="table-names"></a>
### Table Names

Laravel gets the table name from the class name. Roc cannot read a module name, so each model states its table with `table`:

```roc
table = || "notes"
```

`table` is a zero-argument function, not a constant, because a `where` clause can require only a function. A type with no `table` entry is a compile error at the first model verb that names it.

<a name="primary-keys"></a>
### Primary Keys

The primary key is the column `id`, of type `I64`. A model cannot declare a different key. Create the column with `Table.id()` in the [migration](migrations.md#creating-tables).

<a name="column-types"></a>
### Column Types

A model field can have one of these types:

| Type | Column |
| --- | --- |
| `I64` | An integer column, such as `id` or `user_id`. |
| `Str` | A string or text column. |
| `Bool` | A boolean column. |
| `Timestamp` | A timestamp column. |
| `PasswordHash` | A password hash, from `Hash.make!`. See [hidden columns](#hidden-columns). |
| `RememberToken` | The remember token of the [session guard](authentication.md). |
| `Nullable(a)` | A column that can hold null. |

The record must name each column that it reads. It can leave out a column of the table. A field with no column, or a column with a value of the wrong type, fails the verb with `Framework(failure)` when it runs.

<a name="nullable-columns"></a>
### Nullable Columns

`Nullable(a)` is a platform type with two tags, `Null` and `Value(a)`:

```roc
body : Nullable(Str),
```

Write `Value("text")` for a value and `Null` for no value. To make a `Nullable` from a `Try`, call `Nullable.from_try`. A page reads a `Nullable` as the value or `null`.

> [!WARNING]
> A bare `Null` with no other type information has no type. Annotate the value, or put it in a record whose type is known, such as a `Fillable` record.

<a name="timestamps"></a>
### Timestamps

A write through a model fills `created_at` and `updated_at` by field name. `create!` sets both columns. `update!` sets `updated_at`, unless the fields set it. A model with no `updated_at` field gets no `updated_at` value. Create the two columns with `Table.timestamps()`.

`Timestamp.now!()` returns the current time and cannot fail. `Timestamp` has no JSON form. To send a timestamp to a page, call `timestamp.to_rfc3339()`, which gives text such as `2026-12-05T02:16:02.123456Z`.

<a name="model-verbs"></a>
## Model Verbs

A model verb is an effect that reads or writes rows of one model. Each verb returns `Try(_, Laravel.Error)`, except `query`, which starts a [query chain](queries.md) and runs nothing. Every database failure is `Framework(failure)`. A write runs no model event.

<a name="forwarding-entries"></a>
### Forwarding Entries

A model gets each verb with a forwarding entry of two lines. The first line is the annotation, and it is required. The second line names the generic verb in the `Model` module:

```roc
find_or_fail! : Model.FindOrFail(Note)
find_or_fail! = Model.find_or_fail!
```

A model adds only the verbs it uses:

| Entry | Forwarding type | Call | Result |
| --- | --- | --- | --- |
| `find! = Model.find!` | `Model.Find(Note)` | `Note.find!(id)` | `Try(Try(Note, [NotFound]), Laravel.Error)` |
| `find_or_fail! = Model.find_or_fail!` | `Model.FindOrFail(Note)` | `Note.find_or_fail!(id)` | `Try(Note, Laravel.Error)` |
| `first_where! = Model.first_where!` | `Model.FirstWhere(Note, _)` | `Note.first_where!(filter)` | `Try(Try(Note, [NotFound]), Laravel.Error)` |
| `create! = Model.create!` | `Model.Create(Note, Fillable)` | `Note.create!(fields)` | `Try(Note, Laravel.Error)` |
| `query = Model.query` | `Model.Query(Note)` | `Note.query()` | A [query chain](queries.md) |
| `update! = Model.update!` | `Model.Update(Note, fields)` | `note.update!(fields)` | `Try(Note, Laravel.Error)` |
| `delete! = Model.delete!` | `Model.Delete(Note)` | `note.delete!()` | `Try({}, Laravel.Error)` |

<a name="retrieving-single-models"></a>
### Retrieving Single Models

`find!` reads the row with an id. The first `?` passes a failure up and leaves `Try(Note, [NotFound])`, so the handler decides what a missing row means:

```roc
match Note.find!(id)? {
	Ok(note) => Ok(Inertia.render("Notes/Show", { note: note.to_prop() }))
	Err(NotFound) => Ok(Inertia.render("Notes/Missing", { id }).status(404))
}
```

`find_or_fail!` returns `Err(Abort(404))` for a missing row, as Laravel's `findOrFail` does:

```roc
note = Note.find_or_fail!(id)?
```

`first_where!` reads the first row that matches a filter record. Each field of the record is one equality, and the fields join with AND:

```roc
taken = match User.first_where!({ email: email })? {
	Ok(_) => Bool.True
	Err(NotFound) => Bool.False
}
```

> [!WARNING]
> Write `{ email: email }`, not `{ email }`. In Roc, `{ email }` is a block that returns `email`, not a record. A filter that is not a record fails the verb with `Framework(failure)`.

For a route parameter, such as the note in `/notes/{note}`, use route model binding with `request.model!`. The [routing documentation](routing.md) describes it.

<a name="inserting-models"></a>
### Inserting Models

`create!` inserts a row and returns the model as the database holds it. The model states the fillable columns one time, as the type `Fillable`, and the `create!` annotation names it:

```roc
Fillable : { user_id : I64, title : Str, body : Nullable(Str) }

create! : Model.Create(Note, Fillable)
create! = Model.create!
```

A handler then passes a record with every fillable column:

```roc
note = Note.create!({ user_id: user_id, title: form.title, body: form.body })?
```

A wrong or missing field is a compile error. Leave `id`, `created_at`, and `updated_at` out of `Fillable`. The database and the model fill them.

A password is never hashed for you. Call `Hash.make!` in the record:

```roc
user = User.create!({
	name: form.name,
	email: form.email,
	email_verified_at: Null,
	password: Hash.make!(form.password)?,
})?
```

<a name="updating-models"></a>
### Updating Models

`update!` writes fields to one row and returns the row as the database holds it. The record type of `Model.Update` states the columns that an update accepts:

```roc
update! : Model.Update(Note, { title : Str, body : Nullable(Str) })
update! = Model.update!
```

Call it on a model value:

```roc
updated = note.update!({ title: form.title, body: form.body })?
```

`update!` reads the row id from the `id` field. An update of a row that is gone returns `Framework(failure)`. To update many rows at once, end a query chain with `update!`. See [chain updates and deletes](queries.md#chain-updates-and-deletes).

<a name="deleting-models"></a>
### Deleting Models

`delete!` deletes one row. It needs one more entry, `id`, which returns the id of the row:

```roc
delete! : Model.Delete(Note)
delete! = Model.delete!

id = |note| note.id
```

Call it on a model value:

```roc
note.delete!()?
```

A delete of a row that is gone returns `Ok({})`. A model with no `id` entry gets a "missing method" error at its `delete!` entry.

<a name="models-as-props"></a>
## Models as Props

A model with no hidden column can go to a page as it is. Add `encoder_for : _` to its method block:

```roc
Tag := { id : I64, name : Str }.{
	parser_for : _
	encoder_for : _
	table = || "tags"
}
```

A model with a `Timestamp` field has no JSON form, because `Timestamp` has none. Give such a model a method that returns a plain record. The notes app names it `to_prop`:

```roc
to_prop : Note -> { id : I64, title : Str, body : Nullable(Str), updated_at : Str }
to_prop = |note| { id: note.id, title: note.title, body: note.body, updated_at: note.updated_at.to_rfc3339() }
```

A handler calls it before it renders the page:

```roc
Ok(Inertia.render("Notes/Show", { note: note.to_prop() }))
```

To send a list or a [paginator](pagination.md), map each model with the method: `notes.map(Note.to_prop)`.

<a name="hidden-columns"></a>
### Hidden Columns

A hidden column is a column that must never reach a page, such as `password`. Laravel lists hidden columns with the `#[Hidden]` attribute. In lararoc, a model with a hidden column has no `encoder_for`, so the compiler refuses it as a prop. Its `to_prop` method leaves the hidden columns out:

```roc
## The user as a shared prop, without the hidden columns `password` and `remember_token`.
to_prop : User -> { id : I64, name : Str, email : Str }
to_prop = |user| { id: user.id, name: user.name, email: user.email }
```

`PasswordHash` and `RememberToken` have no JSON form. If `User` gets `encoder_for : _` by mistake, the compile error says which method is missing.

<a name="the-derive-lines"></a>
### The Derive Lines

Three lines in a method block ask the compiler for a function:

| Line | Gives |
| --- | --- |
| `parser_for : _` | The type reads from a row, a session value, or an event payload. |
| `encoder_for : _` | The type writes to JSON, props, or an event payload. |
| `is_eq : _` | `==` on the type. |

`==` on a nominal type does not compile without `is_eq : _`.
