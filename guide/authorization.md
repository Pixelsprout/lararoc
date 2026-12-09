# Authorization

- [Introduction](#introduction)
- [Writing Policies](#writing-policies)
    - [Abilities](#abilities)
    - [The Access Type](#the-access-type)
- [Authorizing Actions](#authorizing-actions)
    - [Denied Requests](#denied-requests)
    - [Guests](#guests)
    - [Missing Records](#missing-records)
- [Testing Policies](#testing-policies)
    - [Pure Tests](#pure-tests)
    - [Feature Tests](#feature-tests)

<a name="introduction"></a>
## Introduction

A policy decides whether the logged-in user may do an action on one model. It's a module of pure functions called abilities, such as `view` or `update`, and each one accepts the user and the model and returns `Allow` or `Deny`.

To check an ability in a handler, call `Auth.authorize!`. If the ability returns `Deny`, the framework refuses the request with a 403.

Policies need no registration, because a handler passes the ability function itself to `Auth.authorize!`. So nothing is looked up from a string at run time.

> [!NOTE]
> Gates, `Auth.can!`, the `before` hook, abilities with no model or more than one model, a nullable user, and a deny with a custom message aren't supported yet.

<a name="writing-policies"></a>
## Writing Policies

<a name="abilities"></a>
### Abilities

Put each policy in the `policies` directory. In the notes app, `policies/NotePolicy.roc` lets only the owner of a note view, update, or delete it:

```roc
import pf.Auth
import ../models/Note as Note
import ../models/User as User

NotePolicy := [].{
	view : User, Note -> Auth.Access
	view = owns

	update : User, Note -> Auth.Access
	update = owns

	delete : User, Note -> Auth.Access
	delete = owns
}

owns : User, Note -> Auth.Access
owns = |user, note| if user.id == note.user_id Allow else Deny
```

An ability is a pure function, so it sees only its two arguments and can't query the database or read the session. The first argument is the logged-in user, as the session guard's model, and the second is the model that the action is on.

<a name="the-access-type"></a>
### The Access Type

`Auth.Access` is the closed union `[Allow, Deny]`. An ability returns `Access`, not `Bool`, so a later release can add a tag, such as a deny with a message, without you changing your policies.

<a name="authorizing-actions"></a>
## Authorizing Actions

Call `Auth.authorize!` in a handler with the ability and the model. If the ability returns `Allow`, it returns `Ok({})` and the handler carries on:

```roc
destroy! : Request => Try(Redirect, Laravel.Error)
destroy! = |request| {
	note : Note
	note = request.model!("note")?
	Auth.authorize!(NotePolicy.delete, note)?
	note.delete!()?
	Redirect.route("notes.index", {})
		.flash("toast", success("Note deleted."))
		|> Ok
}
```

If the handler validates a form, you can authorize in the form's input type instead, so the check runs before the rules. The notes app does this in `UpdateNote`, and the [validation documentation](validation.md#authorizing-the-input) shows how.

`Auth.authorize!` decodes the logged-in user from the row that the session guard keeps, as `Auth.user!` does, into the model type that the ability accepts first. Then it runs the ability with that user and the model.

`Auth.authorize!` fails with a framework failure if the user model's `table()` isn't the guard table, or if you call it outside a request, such as in a command or a seeder.

<a name="denied-requests"></a>
### Denied Requests

When the ability returns `Deny`, `Auth.authorize!` fails with the framework's 403 error, "This action is unauthorized.", and the `?` stops the handler there. The framework then sends the 403 in the form the client expects:

| Client | Response |
| --- | --- |
| An Inertia visit | The error page component, with the prop `error: { status, message }` |
| A JSON request | `{"message": "This action is unauthorized."}` |
| A plain browser request | The framework's HTML error page |

Set the error page component in the `error_page` field of the Inertia middleware. The notes app sets it to `Error`, and the [Inertia documentation](inertia.md#error-pages) covers error pages in full.

> [!NOTE]
> The 403 is a framework failure instead of `Abort(403)`, because `Abort` carries no message.

<a name="guests"></a>
### Guests

If a guest reaches `Auth.authorize!`, they get the same 403, and the ability doesn't run. That's rare, because most routes that authorize also have the [`Authenticate`](authentication.md#protecting-routes) route middleware, which sends a guest to the login page before the handler runs.

<a name="missing-records"></a>
### Missing Records

`Auth.authorize!` checks a model that the handler has already loaded with `request.model!`. So if the route parameter matches no row, the request gets a 404 before `Auth.authorize!` runs, but another user's note gets a 403.

<a name="testing-policies"></a>
## Testing Policies

<a name="pure-tests"></a>
### Pure Tests

An ability is a pure function, so you can test it with a top-level `expect`, without the [host](installation.md#meet-lararoc) or a database. Put the `expect` lines in the policy file:

```roc
expect NotePolicy.view(user(1), note(1)) == Allow
expect NotePolicy.view(user(2), note(1)) == Deny
expect NotePolicy.update(user(2), note(1)) == Deny
expect NotePolicy.delete(user(2), note(1)) == Deny
```

The `user` and `note` helpers build plain model values. Since nothing writes them to the database, `user` can build its `PasswordHash` directly. The helpers need two more imports:

```roc
import pf.PasswordHash
import pf.Timestamp

user : I64 -> User
user = |id| User.{
	id,
	name: "Ann",
	email: "ann@example.com",
	email_verified_at: Null,
	password: PasswordHash.{ hash: "" },
	remember_token: Null,
	created_at: Timestamp.from_parts(0, 0),
	updated_at: Timestamp.from_parts(0, 0),
}

note : I64 -> Note
note = |user_id| Note.{
	id: 1,
	user_id,
	title: "a",
	body: Null,
	created_at: Timestamp.from_parts(0, 0),
	updated_at: Timestamp.from_parts(0, 0),
}
```

Run the pure tests:

```shell
roc test main.roc
```

<a name="feature-tests"></a>
### Feature Tests

To check the 403 through the host, write a feature test that sends the request as another user with `acting_as`, then assert the status and the error page:

```roc
a_user_cannot_view_another_users_note : Test
a_user_cannot_view_another_users_note = Test.new("a user cannot view another user's note", |{}| {
	intruder = User.factory().create!()?
	note = Note.factory().create!()?
	_ = Test.request("/notes/${note.id.to_str()}")
		.acting_as(intruder)
		.header("X-Inertia", "true")
		.send!()
		.assert_status!(403)
		.assert_inertia!(|page| page
			.component("Error")
			.equals("error.message", "This action is unauthorized."))
	Ok({})
})
```

For more on `acting_as` and the page checks, see the [HTTP tests documentation](http-tests.md).
