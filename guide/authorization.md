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

A policy decides whether the logged-in user may do an action on one model. In lararoc, a policy is a module of pure functions. Each function is an ability, such as `view` or `update`. An ability accepts the user and the model and returns `Allow` or `Deny`.

A handler authorizes an action with `Auth.authorize!`. If the ability denies, the framework refuses the request with 403.

The bootstrap file registers no policy. A handler passes the ability function itself, so nothing is resolved from a string at run time.

> [!NOTE]
> Gates, `Auth.can!`, the `before` hook, abilities with no model or more than one model, a nullable user, and a deny with a custom message are not supported yet.

<a name="writing-policies"></a>
## Writing Policies

<a name="abilities"></a>
### Abilities

Put each policy in the `policies` directory. The notes app has `policies/NotePolicy.roc`. Only the owner of a note views, updates, or deletes it:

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

An ability is a pure function. It reads only its two arguments. It cannot query the database or read the session.

The first argument is the model of the session guard. The second argument is the model that the action is on.

<a name="the-access-type"></a>
### The Access Type

`Auth.Access` is the closed union `[Allow, Deny]`. An ability returns `Access`, not `Bool`, so later releases can add tags such as a deny with a message without a change to your policies.

<a name="authorizing-actions"></a>
## Authorizing Actions

Call `Auth.authorize!` in a handler with the ability and the model. It returns `Ok({})` when the ability allows:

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

A handler that validates a form can authorize in the form's input type instead, so the check runs before the rules. The notes app's `UpdateNote` does that, and the [validation documentation](validation.md#authorizing-the-input) shows it.

`Auth.authorize!` decodes the logged-in user from the row that the session guard keeps, as `Auth.user!` does. The type of the ability's first argument selects the user model. Then it runs the ability with the user and the model.

If the user model's `table()` is not the guard table, `Auth.authorize!` fails with a framework failure. Outside a request, such as in a command or a seeder, it also fails with a framework failure.

<a name="denied-requests"></a>
### Denied Requests

When the ability returns `Deny`, `Auth.authorize!` fails with the framework's 403 error, "This action is unauthorized.". The `?` passes it up, and the handler stops. The framework renders the 403 for the client:

| Client | Response |
| --- | --- |
| An Inertia visit | The error page component, with the prop `error: { status, message }` |
| A JSON request | `{"message": "This action is unauthorized."}` |
| A plain browser request | The framework's HTML error page |

The `error_page` field of the Inertia middleware names the error page component. The notes app uses `Error`. The [Inertia documentation](inertia.md#error-pages) describes it.

The 403 is a framework failure, not `Abort(403)`, because `Abort` carries no message. Your handler does not match on it.

<a name="guests"></a>
### Guests

A guest gets the same 403, and the ability does not run. Most routes that authorize also have the `Authenticate` route middleware, so a guest goes to the login page before the handler runs. The [authentication documentation](authentication.md#protecting-routes) describes `Authenticate`.

<a name="missing-records"></a>
### Missing Records

`Auth.authorize!` does not find the record. The handler finds it first with `request.model!`. A route parameter that names no row gives 404 before `Auth.authorize!` runs. Another user's note gives 403, not 404.

<a name="testing-policies"></a>
## Testing Policies

<a name="pure-tests"></a>
### Pure Tests

An ability is a pure function, so a top-level `expect` tests it with no [host](installation.md#meet-lararoc) and no database. Put the `expect` lines in the policy file:

```roc
expect NotePolicy.view(user(1), note(1)) == Allow
expect NotePolicy.view(user(2), note(1)) == Deny
expect NotePolicy.update(user(2), note(1)) == Deny
expect NotePolicy.delete(user(2), note(1)) == Deny
```

The helpers build plain model values. A test value can build a `PasswordHash` directly, because no row is written. The helpers need two more imports:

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

A feature test checks the 403 through the host. Send the request as another user with `acting_as`, and assert the status and the error page:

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

The [HTTP tests documentation](http-tests.md) describes `acting_as` and the page checks.
