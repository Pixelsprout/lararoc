# Validation

- [Introduction](#introduction)
- [Validation Quickstart](#validation-quickstart)
    - [Defining the Routes](#defining-the-routes)
    - [Creating the Input Type](#creating-the-input-type)
    - [Writing the Validation Logic](#writing-the-validation-logic)
    - [Displaying the Validation Errors](#displaying-the-validation-errors)
    - [Optional Fields](#optional-fields)
    - [Validation Error Response Format](#validation-error-response-format)
- [Input Types](#input-types)
    - [Authorizing the Input](#authorizing-the-input)
    - [Sharing Rules Between Input Types](#sharing-rules-between-input-types)
- [Inline Rule Sets](#inline-rule-sets)
- [Working With Validated Input](#working-with-validated-input)
    - [Field Types](#field-types)
- [Old Input](#old-input)
- [Available Validation Rules](#available-validation-rules)
- [App Rules](#app-rules)
- [Rule Set Mistakes](#rule-set-mistakes)

<a name="introduction"></a>
## Introduction

`request.validate!` checks the input of a request against a rule set and reads it into a typed record. The rules usually live on an input type: a record type in `http/requests/` that also says who may submit the form. The rule set is a record too, and each field holds a list of `Rule` tags. If the input fails, the framework sends the errors back to the form, and the handler does not continue.

For a one-off form, `request.validate_with!(rules)` accepts the rule set inline instead.

<a name="validation-quickstart"></a>
## Validation Quickstart

<a name="defining-the-routes"></a>
### Defining the Routes

The notes app has a page that shows the form, and a route that stores the note:

```roc
Route.group([Authenticate], [
	Route.get("/notes/create", Notes.create!).name("notes.create"),
	Route.post("/notes", Notes.store!).name("notes.store"),
])
```

<a name="creating-the-input-type"></a>
### Creating the Input Type

The note form gets its own file, `http/requests/StoreNote.roc`. The record type lists the validated fields and their types, and the method block holds the rules and who may submit the form:

```roc
import pf.Laravel
import pf.Nullable
import pf.Request

StoreNote := { title : Str, body : Nullable(Str) }.{
	parser_for : _

	rules = || { title: [Required, String, Max(255)], body: [Nullable, String] }

	authorize! : Request => Try({}, Laravel.Error)
	authorize! = |_request| Ok({})
}
```

The notes routes already require a logged-in user, so `authorize!` lets anyone through.

> [!NOTE]
> `parser_for : _` asks the compiler to write the code that reads the input into the record. A [model](models.md) uses the same line to read a row from the database. Roc doesn't write this code for a nominal type unless you ask, as the [Roc language reference](https://github.com/roc-lang/roc/blob/0.1.0/docs/langref/parsers.md#nominal-types) explains.

<a name="writing-the-validation-logic"></a>
### Writing the Validation Logic

Annotate the line before `validate!` with the input type, then call `validate!` with no argument and `?`:

```roc
store! : Request => Try(Redirect, Laravel.Error)
store! = |request| {
	form : StoreNote
	form = request.validate!()?
	user_id = Auth.id!()?
	note = Note.create!({ user_id: user_id, title: form.title, body: form.body })?
	Ok(Redirect.route("notes.show", { note: note.id }))
}
```

The annotation is how `validate!` finds the rules, so leave it in. The handler reads `form.title` and `form.body` as plain fields and copies them into `create!`. `create!` accepts its fillable columns as a record type, so a missing or misspelled field is a compile error.

<a name="displaying-the-validation-errors"></a>
### Displaying the Validation Errors

If the input fails the rules, `validate!` fails with a [`Framework` error](responses.md#the-error-union), and the `?` passes it up and stops the handler there. The framework then sends the response for it.

For a browser form, the framework redirects back to the previous page and puts the errors and the old input in the session. The next Inertia page receives the `errors` prop, with the first message of each field:

```json
{ "errors": { "title": "The title field is required." } }
```

The Inertia middleware adds the `errors` prop to every page, so `share!` does not add it. The page component reads `errors.title` next to the field.

<a name="optional-fields"></a>
### Optional Fields

Give an optional field the `Nullable` rule and the type `Nullable(Str)`. A field that is absent, `null`, or empty reads as `Null`:

```roc
StoreNote := { title : Str, body : Nullable(Str) }.{
	# ...
	rules = || { title: [Required, String, Max(255)], body: [Nullable, String] }
}
```

With the form body `title=Hi&body=`, `form.body` is `Null`. With `title=Hi&body=Text`, it is `Value("Text")`.

Before the rules run, the `global` middleware group trims the input and turns an empty value into `null`. For the details, see the [requests documentation](requests.md#input-trimming-and-normalization).

<a name="validation-error-response-format"></a>
### Validation Error Response Format

A request that expects JSON gets status 422 and the errors as JSON:

```json
{
    "message": "The title field is required.",
    "errors": {
        "title": ["The title field is required."]
    }
}
```

`validate!` checks the fields in the order of their names, which Roc sorts. The first field that fails gives `message`, and if there are more errors, the message ends with a count of them: `The title field is required. (and 1 more error)`.

<a name="input-types"></a>
## Input Types

An input type is a nominal record with three entries in its method block, and `validate!` needs all three:

| Entry | What it gives `validate!` |
| --- | --- |
| `parser_for : _` | the code that reads the validated input into the record |
| `rules` | the rule set, from a function with no arguments |
| `authorize!` | the check of who may submit the input, as `Request => Try({}, Laravel.Error)` |

Put each input type in its own file in `http/requests/`, named for the handler that uses it, such as `StoreNote` or `UpdateNote`.

<a name="authorizing-the-input"></a>
### Authorizing the Input

`validate!` runs `authorize!` before it checks the rules. So if the visitor isn't allowed to submit the form, they get a 403 error response instead of a list of validation errors. Roc has no optional methods, so every input type needs an `authorize!`, even when anyone may submit the form. The common cases fit on one line:

```roc
# anyone
authorize! = |_request| Ok({})

# a logged-in user
authorize! = |_request| Auth.id!().map_ok(|_| {})
```

For a guest, `Auth.id!` fails with the unauthenticated error, so a JSON client gets 401 and a browser goes to the login page.

To check a [policy](authorization.md), find the model and authorize it. The notes app's `UpdateNote` lets only the owner of the note submit it:

```roc
import pf.Auth
import pf.Laravel
import pf.Nullable
import pf.Request
import ../../models/Note as Note
import ../../policies/NotePolicy as NotePolicy
import StoreNote

UpdateNote := { title : Str, body : Nullable(Str) }.{
	parser_for : _

	rules = StoreNote.rules

	authorize! : Request => Try({}, Laravel.Error)
	authorize! = |request| {
		note : Note
		note = request.model!("note")?
		Auth.authorize!(NotePolicy.update, note)
	}
}
```

Keep the annotation on `authorize!`. Without it, Roc infers a pure function from the body, and an `authorize!` that calls an effect such as `request.model!` fails to compile.

The handler then calls `request.model!` again to update the note. The request kept the row that `authorize!` found, so this call runs no query, and the handler still reads in order: validate, then find, then write:

```roc
update! : Request => Try(Redirect, Laravel.Error)
update! = |request| {
	form : UpdateNote
	form = request.validate!()?
	note : Note
	note = request.model!("note")?
	updated = note.update!({ title: form.title, body: form.body })?
	Ok(Redirect.route("notes.show", { note: updated.id }))
}
```

If the note does not exist, the `model!` call in `authorize!` fails with 404 before the policy runs.

<a name="sharing-rules-between-input-types"></a>
### Sharing Rules Between Input Types

`StoreNote` and `UpdateNote` validate the same fields but authorize differently, so they are two types. `rules = StoreNote.rules` gives `UpdateNote` the same rule set without a copy.

`Unique` accepts the table as text, so get it from the model: `Unique(Note.table(), "title")`. The column is still text, so a wrong column compiles and fails at the first request.

<a name="inline-rule-sets"></a>
## Inline Rule Sets

If only one handler validates a form, and the form needs no `authorize!` check, you can pass the rules straight to `request.validate_with!` and annotate the result with a plain record:

```roc
store! : Request => Try(Redirect, Laravel.Error)
store! = |request| {
	credentials : { email : Str, password : Str }
	credentials = request.validate_with!({ email: [Required, String, Email], password: [Required, String] })?
	Auth.attempt!(credentials)?
	Ok(Redirect.intended("notes.index", {}))
}
```

`validate_with!` does not authorize, so it suits a login or a registration form, which a guest submits. Everything else on this page applies to both calls.

<a name="working-with-validated-input"></a>
## Working With Validated Input

Both calls read each field of the rule set into the record. The input is the query string, with the form body or the JSON body over it.

Each field of the record must have a rule. If one has no rule, the request fails with a 500, and the error message says which field. A field that isn't `Nullable` must have a value, so give it `Required`.

<a name="field-types"></a>
### Field Types

A field of the record can have one of these types:

| Type | Reads |
| --- | --- |
| `Str` | a text value |
| `Nullable(Str)` | a text value, or `Null` for a field that is absent, `null`, or empty |
| an integer type, such as `I64` or `U32` | a JSON number, or text such as `7` |
| `Dec` | a JSON number, or text such as `2.5` |
| `Bool` | a JSON bool, or `1`, `0`, `true`, or `false` |

A form body sends every value as text, so an integer, a `Dec`, and a `Bool` also read from text:

```roc
form : { count : I64, price : Dec, done : Bool }
form = request.validate_with!({ count: [Required], price: [Required], done: [Required] })?
```

<a name="old-input"></a>
## Old Input

When a browser form fails validation, the framework flashes the old input to the session for the next request. The old input has no `password`, `password_confirmation`, or `current_password` field.

An Inertia form keeps what the visitor typed across the redirect, so the page doesn't need the old input. If a handler needs an old value, read it from the session key `_old_input`, such as `Session.get!("_old_input.title")`.

<a name="available-validation-rules"></a>
## Available Validation Rules

`Rule` is a closed tag union. Each tag is a built-in rule and maps to one Laravel rule:

| Tag | Laravel rule | Meaning |
| --- | --- | --- |
| `Required` | `required` | The field is present and not empty. |
| `Nullable` | `nullable` | The field can be `null`. |
| `String` | `string` | The field is text. |
| `Email` | `email` | The field is an email address. |
| `Max(n)` | `max:n` | The text has at most `n` characters. |
| `Min(n)` | `min:n` | The text has at least `n` characters. |
| `Confirmed` | `confirmed` | The field `<field>_confirmation` has the same value. |
| `Unique(table, column)` | `unique:table,column` | No row of `table` has the value in `column`. |

`Max` and `Min` measure the length of text only. There's no numeric size rule yet. `Unique` queries the default database connection and checks every row, so it can't skip the row being edited yet. On an edit form, a value the visitor didn't change, such as their own email, fails as taken.

The registration handler of the notes app uses most of the rules:

```roc
form : { name : Str, email : Str, password : Str }
form = request.validate_with!({
	name: [Required, String, Max(255)],
	email: [Required, String, Email, Max(255), Unique("users", "email")],
	password: [Required, String, Min(8), Confirmed],
})?
```

Nested fields, wildcard paths such as `items.*`, custom messages, attribute names, named error bags, and the other Laravel rules aren't supported yet.

<a name="app-rules"></a>
## App Rules

When no built-in rule checks what you need, write an app rule: a function of the field's value that you add to the rule set with `Rule.custom`. The notes app's `StoreNote` uses one to keep note titles from being all capitals:

```roc
import pf.Rule

rules = || { title: [Required, String, Max(255), Rule.custom(not_shouting)], body: [Nullable, String] }

not_shouting : Str -> Try({}, Str)
not_shouting = |title|
	if title == title.with_ascii_uppercased() and title != title.with_ascii_lowercased() {
		Err("The :attribute must not be all capitals.")
	} else {
		Ok({})
	}
```

The function accepts the field's value as text and returns `Err` with the message when the value fails. `:attribute` in the message becomes the field name, as it does in a built-in rule's message. Because the rule is part of the rule set, `validate!` runs it for you, so the handler doesn't change, and `UpdateNote` gets it through `rules = StoreNote.rules`.

The message of an app rule takes its place among the field's other messages, in the order of the rule list. So a title of 256 capitals gets both messages in one response:

```json
{
    "message": "The title field must not be greater than 255 characters. (and 1 more error)",
    "errors": {
        "title": [
            "The title field must not be greater than 255 characters.",
            "The title must not be all capitals."
        ]
    }
}
```

An app rule has these limits:

- It reads the same input as the built-in rules, after the [`global` middleware](requests.md#input-trimming-and-normalization) trims it and turns an empty value into `null`. So it doesn't run when the field is missing or empty, and `Required` decides whether that's an error.
- It receives a number as text, such as `"7"`, so parse it before you compare it.
- It sees only its own field, so a rule that compares two fields isn't supported yet.
- It's a pure function, so it can't query the database. Use `Unique` to check a value against a table.

<a name="rule-set-mistakes"></a>
## Rule Set Mistakes

The rule set is a plain record of tag lists, so the type check doesn't catch every mistake. These mistakes fail the request with a 500 instead, and the error message says which field has the mistake:

- An unknown tag, such as `Requird`.
- A wrong payload, such as `Max(2.5)` or `Unique("users")`.
- A payload on a tag that accepts none, such as `Required(1)`.
- A nested record in the rule set. A rule set has one level of fields.

To catch an unknown tag at compile time, annotate the list as `List(Rule)`:

```roc
title_rules : List(Rule)
title_rules = [Required, String, Max(255)]
```

A [feature test](http-tests.md) that posts the form also catches each of these mistakes.
