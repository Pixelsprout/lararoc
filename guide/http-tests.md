# HTTP Tests

- [Introduction](#introduction)
- [Making Requests](#making-requests)
    - [Request Methods](#request-methods)
    - [Customizing Request Headers](#customizing-request-headers)
    - [Request Bodies](#request-bodies)
    - [Redirects](#redirects)
    - [Session and Cookies](#session-and-cookies)
    - [Authentication](#authentication)
    - [Request Forgery Protection](#request-forgery-protection)
- [Response Assertions](#response-assertions)
    - [Testing JSON APIs](#testing-json-apis)
- [Testing Inertia Pages](#testing-inertia-pages)
    - [Page Checks](#page-checks)
- [Session and Validation Assertions](#session-and-validation-assertions)
    - [Validation Errors](#validation-errors)
    - [Old Input](#old-input)
    - [Authentication Assertions](#authentication-assertions)
- [Available Assertions](#available-assertions)

<a name="introduction"></a>
## Introduction

A feature test sends requests through the application and asserts on each response. The [host](installation.md#meet-lararoc) passes each request straight to the test's application, without a socket. To write, register, and run a feature test, start with the [testing documentation](testing.md).

```roc
the_api_reports_laravels_version : Test
the_api_reports_laravels_version = Test.new("the api reports laravels version", |{}| {
	_ = Test.get!("/api/version")
		.assert_ok!()
		.assert_json!({ laravel: Laravel.version!() })
	Ok({})
})
```

If an assertion fails, it records the failure in the host and still returns the response, so the chain continues.

<a name="making-requests"></a>
## Making Requests

<a name="request-methods"></a>
### Request Methods

`Test.get!(path)` sends a GET request at once and returns a `TestResponse`:

```roc
_ = Test.get!("/login").assert_ok!()
```

To add a user, a header, or a body, build a `Test.Call` instead and send it with `.send!()`. Start it with `Test.request(path)` for a GET, or with `Test.post`, `Test.put`, or `Test.delete` for that method:

```roc
_ = Test.request("/notes").acting_as(user).send!()
_ = Test.post("/notes").form({ title: "Groceries" }).send!()
_ = Test.put("/notes/${note.id.to_str()}").form({ title: "Renamed" }).send!()
_ = Test.delete("/notes/${note.id.to_str()}").send!()
```

For `PATCH` or any other method, set it with `.method`:

```roc
_ = Test.request("/notes/1").method("PATCH").form({ title: "Renamed" }).send!()
```

The methods that build a `Test.Call` are pure, so nothing reaches the application until `.send!()`.

<a name="customizing-request-headers"></a>
### Customizing Request Headers

`.header(name, value)` adds a header to the request:

```roc
_ = Test.request("/notes").header("X-Inertia", "true").acting_as(user).send!()
```

`.with_token(token)` adds an `Authorization: Bearer` header, for a route that a [token guard](authentication.md#authenticating-api-requests) protects:

```roc
_ = Test.request("/api/me").with_token("secret").send!()
```

<a name="request-bodies"></a>
### Request Bodies

Three methods set the body:

- `.form(record)` sends the record as `application/x-www-form-urlencoded`. Each field must be text, a number, or a `Bool`.
- `.json(record)` sends the record as JSON, and sets `Accept: application/json`.
- `.body(text)` sends the text as it is, so set its `content-type` with `.header`.

```roc
_ = Test.post("/notes").form({ title: "Groceries", body: "Milk" }).send!()
_ = Test.post("/notes").json({ title: "" }).send!().assert_status!(422)
_ = Test.post("/echo")
	.body("name=Raw")
	.header("content-type", "application/x-www-form-urlencoded")
	.send!()
```

The last `.body`, `.form`, or `.json` call sets the body. A request with none of them has no body.

If a `.form` record has a nested record or a list, the test fails and the host does not send the request.

<a name="redirects"></a>
### Redirects

`.from(page)` sets the `Referer` header, so a redirect back returns to that page, as it does when the input fails validation:

```roc
_ = Test.post("/notes")
	.acting_as(user)
	.from("/notes/create")
	.form({ title: "", body: "Milk" })
	.send!()
	.assert_redirect_to!("/notes/create")
```

`.follow_redirects()` follows each redirect within the application and returns the last response. The cookies carry over from one request to the next, and a `301`, `302`, or `303` redirect becomes a GET with no body. If the request redirects ten times in a row, the test fails.

```roc
_ = Test.post("/notes")
	.acting_as(user)
	.form({ title: "Groceries" })
	.follow_redirects()
	.send!()
	.assert_inertia!(|page| page.component("Notes/Show"))
```

<a name="session-and-cookies"></a>
### Session and Cookies

Each request starts with no cookies, so to continue the session from an earlier response, pass that response to `.with_cookies_from`:

```roc
asked = Test.get!("/notes/create").assert_redirect_to!("/login")
_ = Test.post("/login")
	.with_cookies_from(asked)
	.form({ email: user.email, password: "password" })
	.send!()
	.assert_redirect_to!("/notes/create")
```

<a name="authentication"></a>
### Authentication

`.acting_as(user)` sends the request as the user. It accepts any record with an `id : I64` field, such as a model that a [factory](factories.md) created:

```roc
user = User.factory().create!()?
_ = Test.request("/notes").acting_as(user).send!().assert_ok!()
```

Only the id reaches the host, which loads the user row through the session guard, so the logged-in user has the same columns as after a real login. If no row has the id, the test fails before the host sends the request, and the error message shows the id.

Because `.acting_as` writes nothing to the session, a request sent with it fails `assert_authenticated!`. It also keeps the user through every redirect that the request follows, even after a logout. So to test a logout, log in for real and send the logout with `.with_cookies_from`:

```roc
user = User.factory().create!()?
logged_in = Test.post("/login").form({ email: user.email, password: "password" }).send!()
_ = Test.post("/logout")
	.with_cookies_from(logged_in)
	.send!()
	.assert_redirect_to!("/")
	.assert_guest!()
```

<a name="request-forgery-protection"></a>
### Request Forgery Protection

The test client sends `sec-fetch-site: same-origin`, so a `POST` passes the forgery check of the `web` group. To test the check, send the header with another value:

```roc
_ = Test.post("/notes").header("sec-fetch-site", "cross-site").form({ title: "x" }).send!()
```

<a name="response-assertions"></a>
## Response Assertions

Chain the assertions on the `TestResponse` that `Test.get!` or `.send!()` returns:

```roc
_ = Test.request("/notes/${note.id.to_str()}")
	.acting_as(intruder)
	.send!()
	.assert_status!(403)
```

`assert_redirect_to!` resolves a path against the origin of the request, so `"/login"` matches `http://localhost/login`.

If the host did not send a request, for example because `.acting_as` found no row, an assertion on its response adds no second failure.

<a name="testing-json-apis"></a>
### Testing JSON APIs

`assert_json!` passes when the JSON body contains the record, even if the body has other fields:

```roc
_ = Test.post("/notes")
	.acting_as(user)
	.json({ title: "" })
	.send!()
	.assert_status!(422)
	.assert_json!({ errors: { title: ["The title field is required."] } })
```

> [!NOTE]
> Give a number literal a suffix, such as `404.U16` or `21.U64`. An unsuffixed literal is a `Dec`, which encodes as `21.0`.

<a name="testing-inertia-pages"></a>
## Testing Inertia Pages

`assert_inertia!` accepts a pure chain of page checks. The host runs each check on the response's Inertia page and records a separate failure for each check that fails:

```roc
_ = Test.request("/notes")
	.acting_as(user)
	.send!()
	.assert_inertia!(|page| page
		.component("Notes/Index")
		.has_count("notes.data", 15)
		.equals("notes.total", 21.U64)
		.equals("notes.data.0.id", newest.id))
```

With no check, `assert_inertia!(|page| page)` passes when the response holds an Inertia page.

<a name="page-checks"></a>
### Page Checks

| Check | Passes when |
| --- | --- |
| `.component(name)` | The page component is `name`. |
| `.has_count(path, count)` | The prop at `path` is a list or a record with `count` items. |
| `.equals(path, value)` | The prop at `path` equals `value`. Records match in any field order. |
| `.flash(path, value)` | The [page flash](inertia.md#page-flash) field at `path` equals `value`. This check does not read the props. |

A path is dotted, and a number selects a list item, such as `notes.data.0.id`. If the prop is missing, `has_count` and `equals` fail. A check that a prop is missing isn't supported yet.

To check a null prop, annotate the value:

```roc
no_user : Nullable({ id : I64 })
no_user = Null
_ = Test.request("/login").header("X-Inertia", "true").send!()
	.assert_inertia!(|page| page.equals("auth.user", no_user))
```

The `.flash` check reads the toast that a handler sends as page flash:

```roc
_ = Test.post("/notes")
	.acting_as(user)
	.form({ title: "Groceries", body: "Milk" })
	.follow_redirects()
	.send!()
	.assert_inertia!(|page| page.flash("toast", { type: "success", message: "Note created." }))
```

<a name="session-and-validation-assertions"></a>
## Session and Validation Assertions

These assertions read the session that the request left. The old input and authentication assertions fail on a route with no session, such as an `api` route, but `assert_invalid!` also reads the JSON `errors` of a 422, so it works on an `api` route too.

<a name="validation-errors"></a>
### Validation Errors

`assert_invalid!(fields)` passes when each field in the list has a validation error. With an empty list, it passes when any field has an error:

```roc
_ = Test.post("/login")
	.from("/login")
	.form({ email: user.email, password: "wrong" })
	.send!()
	.assert_redirect_to!("/login")
	.assert_invalid!(["email"])
```

> [!NOTE]
> If you call `.follow_redirects()`, the final GET takes the flashed errors into the page, so `assert_invalid!` fails on that response. Check the `errors` prop with `.equals("errors.title", "The title field is required.")` instead.

<a name="old-input"></a>
### Old Input

`assert_session_has_input!(key, value)` passes when the request flashed the old input `value` at the dot-notation `key`. `assert_session_missing_input!(key)` passes when the request flashed no old input at `key`, as for a password field:

```roc
_ = Test.post("/register")
	.from("/register")
	.form({ name: "Ada", email: "ada@example.com", password: "password", password_confirmation: "other" })
	.send!()
	.assert_session_has_input!("name", "Ada")
	.assert_session_missing_input!("password")
```

<a name="authentication-assertions"></a>
### Authentication Assertions

`assert_authenticated!()` passes when the session holds a logged-in user after the request. `assert_guest!()` passes when it holds none:

```roc
_ = Test.post("/login")
	.form({ email: user.email, password: "password" })
	.send!()
	.assert_redirect_to!("/notes")
	.assert_authenticated!()
```

<a name="available-assertions"></a>
## Available Assertions

| Assertion | Passes when |
| --- | --- |
| `assert_ok!()` | The status is 200. |
| `assert_status!(code)` | The status is `code`. |
| `assert_redirect_to!(path)` | The response redirects to `path`. |
| `assert_header!(name, value)` | The header `name` has the value `value`. |
| `assert_see!(text)` | The body contains `text`. |
| `assert_dont_see!(text)` | The body does not contain `text`. |
| `assert_json!(record)` | The JSON body contains `record`. |
| `assert_inertia!(checks)` | The response holds an Inertia page, and each page check passes. |
| `assert_invalid!(fields)` | Each field has a validation error. |
| `assert_session_has_input!(key, value)` | The old input at `key` is `value`. |
| `assert_session_missing_input!(key)` | The request flashed no old input at `key`. |
| `assert_authenticated!()` | The session holds a logged-in user. |
| `assert_guest!()` | The session holds no logged-in user. |

For the database assertions, see the [database testing documentation](database-testing.md).
