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

A model is a type that describes one row of one database table, such as `Note` for the `notes` table. It's a nominal record that states its table, and you read and write rows through its model verbs, such as `create!` and `find_or_fail!`.

Each model is one file in the `models` directory, such as `models/Note.roc`. To read many rows, start a [query chain](queries.md) on the model.

> [!NOTE]
> Relationships, model events, accessors, mutators, and soft delete scopes aren't supported yet, so a model holds the foreign key column, such as `user_id`, and you query the other model with it.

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

The record lists the columns, and the method block after `.{` holds two fixed entries followed by the model verbs:

- `parser_for : _` asks the compiler for the function that reads a `Note` from a row. Roc doesn't write this function for a nominal type unless you ask, as the [Roc language reference](https://github.com/roc-lang/roc/blob/0.1.0/docs/langref/parsers.md#nominal-types) explains.
- `table = || "notes"` states the table.

You don't register models anywhere. Because each model states its own table, any file that imports it can call its model verbs or start a query chain on it.

<a name="table-names"></a>
### Table Names

Roc code cannot read a module name, so lararoc can't derive the table from the model. Instead, each model states its table with `table`:

```roc
table = || "notes"
```

`table` is a zero-argument function, not a constant, because a `where` clause can require only a function. If a type has no `table` entry, the compiler reports an error at the first model verb that uses it.

<a name="primary-keys"></a>
### Primary Keys

The primary key is the `id` column, of type `I64`, which you create with `Table.id()` in the [migration](migrations.md#creating-tables). Other primary keys aren't supported yet.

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

Each field reads the column of the same name, and the record can leave out columns it doesn't need. If a field has no column, or the column holds a value of the wrong type, the verb fails with `Framework(failure)` when it runs.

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

Model writes fill `created_at` and `updated_at`, but only if the model has a field with that name. `create!` sets both, and `update!` sets `updated_at` unless the fields set it. Create the two columns with `Table.timestamps()`.

`Timestamp.now!()` returns the current time and cannot fail. `Timestamp` has no JSON form, so to send a timestamp to a page, call `timestamp.to_rfc3339()`, which gives text such as `2026-12-05T02:16:02.123456Z`.

<a name="model-verbs"></a>
## Model Verbs

A model verb is an effect that reads or writes rows of one model. Each verb returns `Try(_, Laravel.Error)`, and every database failure comes back as `Framework(failure)`. `query` is the exception: it only starts a [query chain](queries.md), so it runs nothing and returns the chain itself.

<a name="forwarding-entries"></a>
### Forwarding Entries

You give a model each verb with a two-line forwarding entry: a required annotation, then a line that points to the generic verb in the `Model` module:

```roc
find_or_fail! : Model.FindOrFail(Note)
find_or_fail! = Model.find_or_fail!
```

Add only the verbs the model uses:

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

If the row is missing, `find_or_fail!` returns `Err(Abort(404))`, so the `?` stops the request with a 404:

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
> Write `{ email: email }`, not `{ email }`. In Roc, `{ email }` is a block that returns `email`, not a record. If the filter isn't a record, the verb fails with `Framework(failure)`.

For a route parameter, such as the note in `/notes/{note}`, use route model binding with `request.model!`, which the [routing documentation](routing.md) covers.

<a name="inserting-models"></a>
### Inserting Models

`create!` inserts a row and returns the model as the database holds it. The model states the fillable columns once, as the type `Fillable`, and the `create!` annotation uses it:

```roc
Fillable : { user_id : I64, title : Str, body : Nullable(Str) }

create! : Model.Create(Note, Fillable)
create! = Model.create!
```

A handler then passes a record with every fillable column:

```roc
note = Note.create!({ user_id: user_id, title: form.title, body: form.body })?
```

If a field is wrong or missing, the code doesn't compile. Leave `id`, `created_at`, and `updated_at` out of `Fillable`, because the database and the model fill them.

To store a password, hash it with `Hash.make!` in the record, which gives the `PasswordHash` that the field needs:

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

`update!` writes fields to one row and returns the row as the database holds it. The record type in the `Model.Update` annotation lists the columns that `update!` accepts:

```roc
update! : Model.Update(Note, { title : Str, body : Nullable(Str) })
update! = Model.update!
```

Call it on a model value:

```roc
updated = note.update!({ title: form.title, body: form.body })?
```

`update!` finds the row by its `id` field, and if the row is gone, it returns `Framework(failure)`. To update many rows at once, end a query chain with `update!` instead, as [chain updates and deletes](queries.md#chain-updates-and-deletes) shows.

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

If the row is already gone, `delete!` still returns `Ok({})`. If the model has no `id` entry, the compiler reports a "missing method" error at its `delete!` entry.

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

A model with a `Timestamp` field has no JSON form, because `Timestamp` has none, so give it a method that returns a plain record instead. The notes app calls it `to_prop`:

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

A hidden column is a column that must never reach a page, such as `password`. Leave `encoder_for` off a model with a hidden column, so the compiler refuses it as a prop, and leave the hidden columns out of its `to_prop` method:

```roc
## The user as a shared prop, without the hidden columns `password` and `remember_token`.
to_prop : User -> { id : I64, name : Str, email : Str }
to_prop = |user| { id: user.id, name: user.name, email: user.email }
```

`PasswordHash` and `RememberToken` have no JSON form, so if you add `encoder_for : _` to `User` by mistake, the code doesn't compile, and the error says which method is missing.

<a name="the-derive-lines"></a>
### The Derive Lines

Three lines in a method block ask the compiler for a function:

| Line | Gives |
| --- | --- |
| `parser_for : _` | The type reads from a row, a session value, or an event payload. |
| `encoder_for : _` | The type writes to JSON, props, or an event payload. |
| `is_eq : _` | `==` on the type. |

`==` on a nominal type does not compile without `is_eq : _`.
