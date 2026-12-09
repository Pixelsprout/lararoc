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

The session keeps keys and values for one visitor across requests, and the `Session` module reads and writes them. Each effect acts on the session of the current request, so it accepts no request argument:

```roc
import pf.Session

Session.put!("cart.items", [1.U64, 2.U64])?
```

Laravel Rust stores the session, so you choose the store and the lifetime with the `SESSION_*` variables in `.env`, such as `SESSION_DRIVER` and `SESSION_LIFETIME`. For how the `.env` file works, see the [configuration documentation](configuration.md).

<a name="which-requests-have-a-session"></a>
### Which Requests Have a Session

Only a request in the `web` middleware group has a session, because the `web` group runs `StartSession`. A request has no session when:

- The route is in `routing.api`.
- The route excludes `StartSession` with `.without_middleware(StartSession)`.

If the request has no session, a read finds nothing and a write fails with a 500.

<a name="interacting-with-the-session"></a>
## Interacting With the Session

| Effect | Type |
| --- | --- |
| `Session.get!(key)` | `Try(a, [NotFound])` |
| `Session.has!(key)` | `Bool` |
| `Session.put!(key, value)` | `Try({}, Laravel.Error)` |
| `Session.flash!(key, value)` | `Try({}, Laravel.Error)` |
| `Session.forget!(key)` | `Try({}, Laravel.Error)` |

A key is a `Str` and can use dot notation, such as `cart.items`. A value can be anything that encodes as JSON, by the same rules as a [JSON response](responses.md#json-responses).

<a name="retrieving-data"></a>
### Retrieving Data

`Session.get!` reads a value and decodes it as the type you annotate:

```roc
items : Try(List(U64), [NotFound])
items = Session.get!("cart.items")
```

`Session.get!` returns `Err(NotFound)` when the key is missing, when the value does not decode as the annotated type, or when the request has no session. `NotFound` isn't a tag of `Laravel.Error`, so a bare `?` doesn't compile. Match on the result instead, and decide what a missing value means:

```roc
count = match items {
	Ok(list) => list.len()
	Err(NotFound) => 0
}
```

To give a page a value that can be missing, convert the result with [`Nullable.from_try`](inertia.md#nullable-props):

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

`Session.flash!` stores a value for the current request and the next one only:

```roc
Route.get("/session/flash", |_request| {
	Session.flash!("status", "Saved")?
	Ok(Response.json({}))
})
```

To show a flashed value on a page, read it in the [`share!`](inertia.md#shared-props) function of the Inertia middleware and add it to the shared props:

```roc
share! : Request => Try({ status : Nullable(Str) }, Laravel.Error)
share! = |_request| {
	status : Try(Str, [NotFound])
	status = Session.get!("status")
	Ok({ status: Nullable.from_try(status) })
}
```

> [!NOTE]
> For a one-time message on the next page, such as a toast, flash it on the response instead. `Redirect.route("notes.index", {}).flash("toast", ..)` puts the value in the `flash` field of the next page, so you need no session key or prop. The [responses documentation](responses.md#page-flash) has the details.

To flash a session value before a redirect, call `Session.flash!` in the handler and then return the `Redirect`.

<a name="deleting-data"></a>
### Deleting Data

`Session.forget!` removes a key:

```roc
Session.forget!("cart.items")?
```

Login and logout change the session for you, as the [authentication documentation](authentication.md) describes. Effects to regenerate, invalidate, or flush the session aren't supported yet.
