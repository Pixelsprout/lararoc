# HTTP Session

- [Introduction](#introduction)
    - [Which Requests Have a Session](#which-requests-have-a-session)
- [Interacting With the Session](#interacting-with-the-session)
    - [Retrieving Data](#retrieving-data)
    - [Determining if an Item Exists in the Session](#determining-if-an-item-exists-in-the-session)
    - [Storing Data](#storing-data)
    - [Flash Data](#flash-data)
    - [Deleting Data](#deleting-data)

<a name="introduction"></a>
## Introduction

The session is a key and value store that Laravel keeps for one visitor across requests. The `Session` subsystem reads and writes it. Each effect acts on the session of the current request, so it accepts no request argument:

```roc
import pf.Session

Session.put!("cart.items", [1.U64, 2.U64])?
```

Laravel Rust stores the session. The `SESSION_*` variables in `.env`, such as `SESSION_DRIVER` and `SESSION_LIFETIME`, set the store and the lifetime. The [configuration documentation](configuration.md) describes the `.env` file.

<a name="which-requests-have-a-session"></a>
### Which Requests Have a Session

Only a request in the `web` middleware group has a session, because the `web` group runs `StartSession`. A request has no session when:

- The route is in `routing.api`.
- The route excludes `StartSession` with `.without_middleware(StartSession)`.

Without a session, a read finds nothing and a write fails with a 500.

<a name="interacting-with-the-session"></a>
## Interacting With the Session

| Effect | Type |
| --- | --- |
| `Session.get!(key)` | `Try(a, [NotFound])` |
| `Session.has!(key)` | `Bool` |
| `Session.put!(key, value)` | `Try({}, Laravel.Error)` |
| `Session.flash!(key, value)` | `Try({}, Laravel.Error)` |
| `Session.forget!(key)` | `Try({}, Laravel.Error)` |

A key is a `Str` and can use dot notation, such as `cart.items`. A value is any value that encodes as JSON. The [responses documentation](responses.md#json-responses) gives the JSON rules.

<a name="retrieving-data"></a>
### Retrieving Data

`Session.get!` reads a value. Annotate the line before it with the type to decode:

```roc
items : Try(List(U64), [NotFound])
items = Session.get!("cart.items")
```

`Session.get!` returns `Err(NotFound)` when the key is missing, when the value does not decode as the annotated type, or when the request has no session. `NotFound` is not a tag of `Laravel.Error`, so a bare `?` does not compile. Decide what a missing value means:

```roc
count = match items {
	Ok(list) => list.len()
	Err(NotFound) => 0
}
```

To give a page a value that can be missing, convert the result with `Nullable.from_try`:

```roc
status : Try(Str, [NotFound])
status = Session.get!("status")
Ok({ status: Nullable.from_try(status) })
```

<a name="determining-if-an-item-exists-in-the-session"></a>
### Determining if an Item Exists in the Session

`Session.has!` returns `Bool.True` when the key has a value that is not `null`:

```roc
present = Session.has!("cart.items")
```

<a name="storing-data"></a>
### Storing Data

`Session.put!` stores a value until you forget it or the session ends:

```roc
Route.get("/session/put", |_request| {
	Session.put!("cart.items", [1.U64, 2.U64])?
	Ok(Response.json({}))
})
```

<a name="flash-data"></a>
### Flash Data

`Session.flash!` stores a value for the current request and the next request only:

```roc
Route.get("/session/flash", |_request| {
	Session.flash!("status", "Saved")?
	Ok(Response.json({}))
})
```

To show a flashed value on a page, read it in the `share!` function of the Inertia middleware and add it to the shared props:

```roc
share! : Request => Try({ status : Nullable(Str) }, Laravel.Error)
share! = |_request| {
	status : Try(Str, [NotFound])
	status = Session.get!("status")
	Ok({ status: Nullable.from_try(status) })
}
```

> [!NOTE]
> For a one-time message on the next page, such as a toast, use the page flash on the response. `Redirect.route("notes.index", {}).flash("toast", ..)` puts the value in the `flash` field of the next page, not in a session key or a prop. The [responses documentation](responses.md#page-flash) describes it.

There is no `Redirect.with`. To flash a session value before a redirect, call `Session.flash!` in the handler, then return the `Redirect`.

<a name="deleting-data"></a>
### Deleting Data

`Session.forget!` removes a key:

```roc
Session.forget!("cart.items")?
```

The [authentication documentation](authentication.md) describes login and logout, which change the session for you. The platform has no effect to regenerate, invalidate, or flush the session.
