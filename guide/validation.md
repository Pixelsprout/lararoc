# Validation

- [Introduction](#introduction)
- [Validation Quickstart](#validation-quickstart)
    - [Defining the Routes](#defining-the-routes)
    - [Writing the Validation Logic](#writing-the-validation-logic)
    - [Displaying the Validation Errors](#displaying-the-validation-errors)
    - [Optional Fields](#optional-fields)
    - [Validation Error Response Format](#validation-error-response-format)
- [Working With Validated Input](#working-with-validated-input)
    - [Field Types](#field-types)
- [Old Input](#old-input)
- [Available Validation Rules](#available-validation-rules)
- [Rule Set Mistakes](#rule-set-mistakes)

<a name="introduction"></a>
## Introduction

`request.validate!` checks the input of a request against a rule set. The rule set is a record. Each field holds a list of `Rule` tags, as the Laravel rules array does. If the input passes, `validate!` reads the validated input into a typed record. If the input fails, the framework sends the errors back to the form, and the handler does not continue.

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

<a name="writing-the-validation-logic"></a>
### Writing the Validation Logic

Annotate the line before `validate!` with the record of the validated fields, then call `validate!` with the rule set and `?`:

```roc
store! : Request => Try(Redirect, Laravel.Error)
store! = |request| {
	form : { title : Str, body : Nullable(Str) }
	form = request.validate!({ title: [Required, String, Max(255)], body: [Nullable, String] })?
	user_id = Auth.id!()?
	note = Note.create!({ user_id: user_id, title: form.title, body: form.body })?
	Ok(Redirect.route("notes.show", { note: note.id }))
}
```

The annotation selects the type of each field. The rule set says which fields to validate and how.

When two handlers share a form, give the record a name and keep the rule set in one value:

```roc
Notes := [].{
	Form : { title : Str, body : Nullable(Str) }

	store! : Request => Try(Redirect, Laravel.Error)
	store! = |request| {
		form : Form
		form = request.validate!(rules)?
		# ...
	}
}

rules = { title: [Required, String, Max(255)], body: [Nullable, String] }
```

<a name="displaying-the-validation-errors"></a>
### Displaying the Validation Errors

A failed rule set leaves the handler through `?` as a `Framework(failure)`. Do not match on it. The framework renders it with no Roc code.

For a browser form, the framework redirects back to the previous page. It puts the errors and the old input in the session. The next Inertia page gets the `errors` prop, with the first message of each field:

```json
{ "errors": { "title": "The title field is required." } }
```

The Inertia middleware adds the `errors` prop to every page, so `share!` does not add it. The page component reads `errors.title` next to the field.

<a name="optional-fields"></a>
### Optional Fields

Give an optional field the `Nullable` rule and the type `Nullable(Str)`. A field that is absent, `null`, or empty reads as `Null`:

```roc
form : { title : Str, body : Nullable(Str) }
form = request.validate!({ title: [Required, String, Max(255)], body: [Nullable, String] })?
```

With the form body `title=Hi&body=`, `form.body` is `Null`. With `title=Hi&body=Text`, it is `Value("Text")`.

The input is trimmed, and an empty value becomes `null`, before the rules run. The [requests documentation](requests.md#input-trimming-and-normalization) describes these steps.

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

The rule set is checked in the order of its field names, which Roc sorts. The first failed field in that order gives `message`. If there are more errors, the message ends with a count of them, as in Laravel: `The title field is required. (and 1 more error)`.

<a name="working-with-validated-input"></a>
## Working With Validated Input

`validate!` reads each field of the rule set into the record, as Laravel `validated()` does. The input is the query string, with the form body or the JSON body over it.

Each field of the record must have a rule. A field of the record with no rule fails the request with a 500 that names the field. A field of the record that is not `Nullable` must have a value, so give it `Required`.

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
form = request.validate!({ count: [Required], price: [Required], done: [Required] })?
```

<a name="old-input"></a>
## Old Input

When a browser form fails its rule set, the framework flashes the old input to the session for the next request. The old input has no `password`, `password_confirmation`, or `current_password` field.

An Inertia form keeps its own field values across the redirect, so a page does not read the old input. The platform has no `old` helper. The framework keeps the old input under the session key `_old_input`, so a handler can read one value with `Session.get!("_old_input.title")`.

<a name="available-validation-rules"></a>
## Available Validation Rules

`Rule` is a closed tag union. Each tag maps to one Laravel rule:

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

`Max` and `Min` measure the length of text only. There is no numeric size rule. `Unique` queries the default database connection.

The registration handler of the notes app uses most of the rules:

```roc
form : { name : Str, email : Str, password : Str }
form = request.validate!({
	name: [Required, String, Max(255)],
	email: [Required, String, Email, Max(255), Unique("users", "email")],
	password: [Required, String, Min(8), Confirmed],
})?
```

Nested fields, wildcard paths such as `items.*`, custom messages, attribute names, named error bags, and the other Laravel rules are not supported. `Unique` has no `ignore`.

<a name="rule-set-mistakes"></a>
## Rule Set Mistakes

The rule set is a plain record of tag lists, so the type check does not catch every mistake. These mistakes fail the request with a 500 and a message that names the field:

- An unknown tag, such as `Requird`.
- A wrong payload, such as `Max(2.5)` or `Unique("users")`.
- A payload on a tag that takes none, such as `Required(1)`.
- A nested record in the rule set. A rule set has one level of fields.

To catch an unknown tag at compile time, annotate the list as `List(Rule)`:

```roc
title_rules : List(Rule)
title_rules = [Required, String, Max(255)]
```

A [feature test](http-tests.md) that posts the form also catches each of these mistakes.
