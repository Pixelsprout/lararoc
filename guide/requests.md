# HTTP Requests

- [Introduction](#introduction)
- [Accessing the Request](#accessing-the-request)
    - [Route Parameters](#route-parameters)
    - [Request Path and Method](#request-path-and-method)
    - [Request Headers](#request-headers)
- [Input](#input)
    - [Retrieving an Input Value](#retrieving-an-input-value)
    - [JSON Input](#json-input)
    - [Input Trimming and Normalization](#input-trimming-and-normalization)
    - [Body Limits](#body-limits)
- [Validated Input](#validated-input)
- [The Logged-In User and the Session](#the-logged-in-user-and-the-session)

<a name="introduction"></a>
## Introduction

A `Request` is an immutable value that describes one HTTP request. The host builds it before it calls the handler. A handler reads it with pure accessors that have the names of the Laravel `Request` methods.

The request has no setter. State outside the HTTP message, such as the session or the logged-in user, comes from a subsystem effect.

<a name="accessing-the-request"></a>
## Accessing the Request

Every handler takes the request as its one argument:

```roc
import pf.Laravel
import pf.Request
import pf.Response

Users := [].{
	echo! : Request => Try(Response, Laravel.Error)
	echo! = |request| {
		name = request.input("name") ?? "none"
		header = request.header("X-Missing") ?? "none"
		Ok(Response.json({ name: name, header: header }))
	}
}
```

The accessors that can find nothing return `Try(Str, [NotFound])`. Use `??` to give a default, or `match` to act on `Err(NotFound)`.

| Accessor | Type |
| --- | --- |
| `request.method()` | `Str` |
| `request.path()` | `Str` |
| `request.header(name)` | `Try(Str, [NotFound])` |
| `request.bearer_token()` | `Try(Str, [NotFound])` |
| `request.route(name)` | `Try(Str, [NotFound])` |
| `request.input(name)` | `Try(Str, [NotFound])` |
| `request.model!(name)` | `Try(a, Laravel.Error)` |
| `request.validate!()` | `Try(form, Laravel.Error)` |
| `request.validate_with!(rules)` | `Try(form, Laravel.Error)` |

<a name="route-parameters"></a>
### Route Parameters

`request.route` reads a parameter of the matched route:

```roc
Route.put("/items/{id}", Items.echo!)
```

```roc
echo! : Request => Try(Response, Laravel.Error)
echo! = |request| {
	id = request.route("id") ?? "-"
	Ok(Response.text("${request.method()} ${id}"))
}
```

To find a model from a parameter, use `request.model!`. The [routing documentation](routing.md#route-model-binding) describes it.

<a name="request-path-and-method"></a>
### Request Path and Method

`request.path()` returns the path of the request, such as `/users/5`. `request.method()` returns the HTTP method in capitals, such as `GET` or `PUT`.

<a name="request-headers"></a>
### Request Headers

`request.header` returns the value of a header. Names match in any case:

```roc
token = request.header("X-Token") ?? ""
```

<a name="input"></a>
## Input

<a name="retrieving-an-input-value"></a>
### Retrieving an Input Value

`request.input` reads one input value, as Laravel `input` does. It reads the form body or the JSON body first, then the query string:

```roc
name = request.input("name") ?? "none"
```

For `POST /echo?name=query` with the form body `name=Ada`, `request.input("name")` returns `Ok("Ada")`. When the body has no `name` field, it returns `Ok("query")`.

A value is always a `Str`. To read a number, a `Bool`, or a nullable field, use [validation](validation.md), which reads each field into its type.

<a name="json-input"></a>
### JSON Input

A request with a JSON object body gives each top-level field as input. A string, a number, or a bool comes as text:

| JSON body | `request.input("name")` |
| --- | --- |
| `{"name":"Grace"}` | `Ok("Grace")` |
| `{"name":7}` | `Ok("7")` |
| `{"name":true}` | `Ok("true")` |
| `{"name":{"nested":1}}` | the query string value, else `Err(NotFound)` |

Nested fields and arrays are not input values. A JSON body that does not parse gives 400 before the handler runs.

<a name="input-trimming-and-normalization"></a>
### Input Trimming and Normalization

The `global` middleware group runs `TrimStrings` and `ConvertEmptyStringsToNull`, and `request.input` reads the result:

- A value has no leading or trailing whitespace. `name=+Milk+` reads as `"Milk"`.
- A value that is empty after the trim reads as `Err(NotFound)`, as Laravel `input` returns `null`.
- `password`, `password_confirmation`, and `current_password` keep their spaces.

The same rules apply to the query string and to the body.

<a name="body-limits"></a>
### Body Limits

A JSON or URL-encoded body larger than 2 MB gives 413 before the handler runs. A `multipart/form-data` body can be up to 16 MB, but its text fields count against the 2 MB limit. File uploads are not supported.

<a name="validated-input"></a>
## Validated Input

`request.validate!` checks the input against the rules of an input type, a record type in `http/requests/` that carries its rules and says who may submit it. Then it reads the fields into that type:

```roc
form : StoreNote
form = request.validate!()?
```

`request.validate_with!` takes the rule set inline and reads the fields into a plain record:

```roc
form : { title : Str, body : Nullable(Str) }
form = request.validate_with!({ title: [Required, String, Max(255)], body: [Nullable, String] })?
```

Either way, a request that fails the rules does not reach the next line. The [validation documentation](validation.md) describes the rules and the error flow.

<a name="the-logged-in-user-and-the-session"></a>
## The Logged-In User and the Session

The request has no `user()` and no `session()`. Read the logged-in user with the `Auth` subsystem, and the session with the `Session` subsystem:

```roc
user_id = Auth.id!()?
```

The [authentication documentation](authentication.md) describes `Auth`, and the [session documentation](session.md) describes `Session`.
