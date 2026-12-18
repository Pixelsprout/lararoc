# HTTP Responses

- [Introduction](#introduction)
- [Handler Outcomes](#handler-outcomes)
    - [Choosing the Outcome Type](#choosing-the-outcome-type)
    - [Handlers With Two Outcomes](#handlers-with-two-outcomes)
- [Creating Responses](#creating-responses)
    - [JSON Responses](#json-responses)
    - [Text Responses](#text-responses)
    - [Pages](#pages)
    - [Status Codes and Headers](#status-codes-and-headers)
- [Redirects](#redirects)
    - [Redirecting to Named Routes](#redirecting-to-named-routes)
    - [Redirecting to the Intended Page](#redirecting-to-the-intended-page)
- [Page Flash](#page-flash)
- [Errors and Aborts](#errors-and-aborts)
    - [The Error Union](#the-error-union)
    - [Aborting a Request](#aborting-a-request)
    - [Converting Your Own Errors](#converting-your-own-errors)

<a name="introduction"></a>
## Introduction

A handler succeeds with an outcome: an `Inertia.Page`, a `RocSignals.Page`, a `Redirect`, or a `Response`. If something goes wrong, it fails with a [`Laravel.Error`](#the-error-union) instead, and the framework sends the response for you, such as a 404 page or, for a failed validation, a redirect back to the form. So every handler returns a `Try`, such as `Try(Redirect, Laravel.Error)`.

Each outcome is pure data. A constructor such as `Redirect.route` returns a `Redirect`, not a `Try`, so the handler wraps it in the `Ok` tag. When the value is a chain over several lines, pipe it into `Ok` with `|>` at the end, so the chain reads from top to bottom:

```roc
store! : Request => Try(Redirect, Laravel.Error)
store! = |request| {
	form : StoreNote
	form = request.validate!()?
	user_id = Auth.id!()?
	note = Note.create!({ user_id: user_id, title: form.title, body: form.body })?
	Redirect.route("notes.show", { note: note.id })
		.flash("toast", success("Note created."))
		|> Ok
}
```

<a name="handler-outcomes"></a>
## Handler Outcomes

<a name="choosing-the-outcome-type"></a>
### Choosing the Outcome Type

Use the narrowest outcome type:

| Outcome | Use it for | Constructors |
| --- | --- | --- |
| `Inertia.Page` | a handler that renders a page | `Inertia.render` |
| `RocSignals.Page` | a [Roc Signals](roc-signals.md) page | `RocSignals.render` |
| `Redirect` | a handler that redirects | `Redirect.to`, `Redirect.route`, `Redirect.intended` |
| `Response` | a JSON, text or binary body, or a handler with two outcomes | `Response.json`, `Response.text`, `Response.bytes` |

Each type has a `to_response` method, which the route constructor calls on the success value. So a success value with no `to_response` is a compile error.

<a name="handlers-with-two-outcomes"></a>
### Handlers With Two Outcomes

A handler that can render a page or redirect returns `Response`. It calls `.to_response()` in each branch:

```roc
either! : Request => Try(Response, Laravel.Error)
either! = |request|
	if request.path() == "/done" {
		Ok(Redirect.to("/").to_response())
	} else {
		Ok(Inertia.render("Form", {}).to_response())
	}
```

<a name="creating-responses"></a>
## Creating Responses

<a name="json-responses"></a>
### JSON Responses

`Response.json` accepts any value that encodes as JSON and returns a `Response` with status 200:

```roc
Route.get("/version", |_request| Ok(Response.json({ laravel: Laravel.version!() })))
```

A record encodes as a JSON object, and each field name becomes a key exactly as you wrote it. So for a camel case key, write the field in camel case, such as `{ laravelVersion: .. }`. The same rules apply to page props, session values, and page flash values:

- An unsuffixed number literal is a `Dec` and encodes as `1.0`. Write `1.U64` or `7.I64` for a whole number.
- For a JSON `null`, use `Nullable`. `Null` encodes as `null`, and `Value(x)` encodes as `x`.
- A nominal type encodes as JSON only if it defines `encoder_for`.

<a name="text-responses"></a>
### Text Responses

`Response.text` returns a `Response` with a plain text body and status 200:

```roc
store! : Request => Try(Response, Laravel.Error)
store! = |_request| Ok(Response.text("made").status(201).header("X-Proof", "yes"))
```

To send binary data, pass a `List(U8)` and its media type to `Response.bytes`. For example, `Response.bytes(data, "application/cbor")` sends the bytes unchanged. In a feature test, use `Test.post("/echo").bytes(data).send!().assert_bytes!(data)` to compare each byte.

<a name="pages"></a>
### Pages

`Inertia.render` accepts a component name and a props record and returns an `Inertia.Page`:

```roc
show! : Request => Try(Inertia.Page, Laravel.Error)
show! = |_request| Ok(Inertia.render("Welcome", { laravelVersion: Laravel.version!() }))
```

For props and shared props, see the [Inertia documentation](inertia.md).

<a name="status-codes-and-headers"></a>
### Status Codes and Headers

These modifiers work on a `Response`, an `Inertia.Page`, and a `Redirect`:

| Modifier | Result |
| --- | --- |
| `.status(code)` | Sets the status. |
| `.header(name, value)` | Sets a header. It replaces each header with the same name, in any case. |
| `.flash(key, value)` | Adds a [page flash](#page-flash) entry. |
| `.to_response()` | Returns the `Response`. On a `Response`, it returns the same value. |

```roc
Ok(Inertia.render("Notes/Index", {}).status(201))
Ok(Redirect.to("/notes").status(303))
```

`response.find_header(name)` returns the first value of a header, as `Try(Str, [NotFound])`. A [middleware](middleware.md#middleware-and-responses) uses it to read the handler's response.

<a name="redirects"></a>
## Redirects

`Redirect.to` redirects to a path, with status 302:

```roc
destroy! : Request => Try(Redirect, Laravel.Error)
destroy! = |_request| {
	Auth.logout!()?
	Ok(Redirect.to("/"))
}
```

`Redirect.back` isn't supported yet, but a request that fails [validation](validation.md) redirects back by itself.

<a name="redirecting-to-named-routes"></a>
### Redirecting to Named Routes

`Redirect.route` accepts a route name and a record of route parameters:

```roc
Ok(Redirect.route("notes.show", { note: updated.id }))
Ok(Redirect.route("notes.index", {}))
```

The [host](installation.md#meet-lararoc) builds the URL from the name, as [`Url.route!`](routing.md#generating-urls-to-named-routes) does: each field fills the placeholder with the same name in the route's URI, and a field with no placeholder goes in the query string. If the name is unknown or a parameter is missing, the request fails with a 500.

<a name="redirecting-to-the-intended-page"></a>
### Redirecting to the Intended Page

If a guest opens a page that needs a login, `Authenticate` remembers the page and sends them to log in. After they log in, `Redirect.intended` sends them back to that page, or to the named route if there's no page to go back to:

```roc
store! : Request => Try(Redirect, Laravel.Error)
store! = |request| {
	credentials : { email : Str, password : Str }
	credentials = request.validate_with!({ email: [Required, String, Email], password: [Required, String] })?
	Auth.attempt!(credentials)?
	Ok(Redirect.intended("notes.index", {}))
}
```

The redirect back is always a `GET` request, so `Authenticate` remembers only the pages that a guest opens with `GET`. If the guest submitted a form instead, there's no page to go back to, and they land on the named route. For the rest of the login flow, see the [authentication documentation](authentication.md).

<a name="page-flash"></a>
## Page Flash

`.flash(key, value)` sends data to the next page the visitor sees, and to no page after it. On a redirect, that's the page the redirect leads to, so a toast such as "Note deleted." shows up after the visitor lands on the notes list:

```roc
Redirect.route("notes.index", {})
	.flash("toast", { type: "success", message: "Note deleted." })
	|> Ok
```

An `Inertia.Page` has `.flash` too, and then the data comes with that page itself.

The data arrives in the page's `flash` field, not in its props, and the browser doesn't save it in the history. So if the visitor goes back to the page, the toast doesn't show again. The notes app shows toasts this way, with a `use-flash-toast` hook that reads `page.flash.toast` as `{ type, message }`.

The value can be anything that encodes as JSON, and a second `.flash` with the same key replaces it.

> [!WARNING]
> A page flash needs the Inertia middleware. If a route without it, such as an `api` route, returns a page flash, the request fails with a 500.

The page flash is not the session flash, which `Session.flash!` writes to a session key for the next request. For the session flash, see the [session documentation](session.md#flash-data).

<a name="errors-and-aborts"></a>
## Errors and Aborts

<a name="the-error-union"></a>
### The Error Union

`Laravel.Error` is a closed tag union:

```roc
Error : [Abort(U16), MissingEnv(Str), Framework(Failure)]
```

| Tag | Meaning |
| --- | --- |
| `Abort(status)` | Stop the request with an HTTP error status. Laravel renders the error. |
| `MissingEnv(name)` | A required variable of an app-owned config section is missing. The request gets 500. See [configuration](configuration.md). |
| `Framework(failure)` | A framework error inside an effect, such as a failed query or a failed validation. The framework sends the response for it. |

`Laravel.Failure` is opaque. You can pass a `Framework(failure)` up with `?`. You cannot read it, and an application should not build one.

Because the union is closed, `?` passes the error of each effect up with no conversion. A failed validation renders as a redirect back or a 422, and a failed `find_or_fail!` renders as a 404.

In the `web` group, the Inertia middleware can render an HTTP error inside the app's own layout. For how to set up the error page, see the [Inertia documentation](inertia.md).

<a name="aborting-a-request"></a>
### Aborting a Request

`Laravel.abort(status)` returns `Err(Abort(status))` with the success type `Response`. Use it as the whole body of a `Response` handler:

```roc
Route.fallback(|_request| Laravel.abort(404))
```

Inside a body, put it behind `?`:

```roc
admin! : Request => Try(Response, Laravel.Error)
admin! = |request| {
	if request.header("X-Admin").is_err() {
		_ = Laravel.abort(403)?
	}
	Ok(Response.text("hello"))
}
```

A handler of type `Inertia.Page` or `Redirect` returns `Err(Abort(status))` itself:

```roc
redirect! : Request => Try(Redirect, Laravel.Error)
redirect! = |request| match request.route("id") {
	Ok(id) => Ok(Redirect.route("users.show", { id: id }))
	Err(NotFound) => Err(Abort(404))
}
```

To refuse a request with 403 from a policy, use [`Auth.authorize!`](authorization.md#authorizing-actions).

<a name="converting-your-own-errors"></a>
### Converting Your Own Errors

An error tag of your own cannot leave a handler. Convert it where it occurs, with `?` and a function:

```roc
reserve!(id) ? |OutOfStock| Abort(409)
```

A Roc `crash` is not an error: the host reports the message and stops the process, so `Try` is the only way to recover.
