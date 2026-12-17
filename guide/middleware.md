# Middleware

- [Introduction](#introduction)
- [Defining Middleware](#defining-middleware)
    - [Middleware and Responses](#middleware-and-responses)
    - [Stopping a Request](#stopping-a-request)
- [Registering Middleware](#registering-middleware)
    - [Middleware Groups](#middleware-groups)
    - [Excluding Middleware](#excluding-middleware)
- [Route Middleware](#route-middleware)
    - [Authenticate](#authenticate)
    - [AuthenticateToken](#authenticatetoken)
    - [RedirectIfAuthenticated](#redirectifauthenticated)

<a name="introduction"></a>
## Introduction

A middleware runs before the handler and again after it. Before the handler, it can stop the request, as `Authenticate` does when it sends a guest to the login page. After the handler, it can change the status and the headers of the response.

There are three kinds of middleware:

- An app middleware is a function that you write. You add it to a middleware group in the bootstrap file.
- A built-in middleware is a framework middleware in a middleware group, such as `StartSession`. A route can exclude one by tag.
- A route middleware is a framework middleware that one route or one route group adds by tag, such as `Authenticate`.

<a name="defining-middleware"></a>
## Defining Middleware

Put each middleware in its own file in `http/middleware`. A middleware is a `handle!` function that accepts the `Request` and a `Next`. `Middleware.new` makes a `Middleware` value from it:

```roc
import pf.Laravel
import pf.Middleware
import pf.Next
import pf.Request
import pf.Response

ExampleMiddleware := [].{
	middleware : Middleware
	middleware = Middleware.new(handle!)

	handle! : Request, Next => Try(Response, Laravel.Error)
	handle! = |request, next| Ok(next.run!(request))
}
```

`next.run!(request)` runs the rest of the pipeline and returns the `Response`. The `Request` has no setter, so the rest of the pipeline gets the original request.

A middleware can call effects, such as `Auth.user!` or `Session.get!`. Read input from the query string in a middleware. The framework loads the body only for its own checks, such as the `_method` field of a form or the CSRF token, so `request.input` sees body fields for some requests and not for others.

<a name="middleware-and-responses"></a>
### Middleware and Responses

Code before `next.run!` runs before the handler. Code after it runs after the handler. A middleware reads the response with the `status` and `headers` fields and with `find_header`, and changes it with `.status` and `.header`:

```roc
stamp : Middleware
stamp = Middleware.new(|request, next| {
	response = next.run!(request)
	seen = match response.find_header("X-From-Handler") {
		Ok(value) => value
		Err(NotFound) => "nothing"
	}
	Ok(response.status(203).header("X-Seen", seen))
})
```

`headers` is a `List({ name : Str, value : Str })`. `find_header` matches names in any case and returns the first value. `.header` replaces each header with the same name, in any case.

A middleware cannot read or change the body of the response from `next.run!`, because the [host](installation.md#meet-lararoc) holds the body. The headers that the middleware returns replace the headers of that response, so a repeated header such as `set-cookie` stays repeated.

`next.run!` returns a plain `Response`, not a `Try`. If the handler fails, the middleware gets a response with the error status, such as 404 or 500.

<a name="stopping-a-request"></a>
### Stopping a Request

To stop a request, return a response without a call to `next.run!`, or return an error:

```roc
token : Middleware
token = Middleware.new(|request, next| {
	match request.header("X-Token") {
		Ok(_) => Ok(next.run!(request))
		Err(NotFound) => Err(Abort(403))
	}
})
```

Either way, the handler does not run. For `Abort` and the other error tags, see the [responses documentation](responses.md#errors-and-aborts).

<a name="registering-middleware"></a>
## Registering Middleware

<a name="middleware-groups"></a>
### Middleware Groups

In the bootstrap file, add each app middleware to one middleware group with `Middleware.append`:

```roc
application : Application
application = Application.{
	routing: Application.Routing.{
		web: Web.routes,
	},
	middleware: Application.Groups.{
		web: [
			Middleware.append(HandleInertiaRequests.middleware),
			Middleware.append(ExampleMiddleware.middleware),
		],
	},
}
```

There are three middleware groups:

| Group | Runs for | Framework middleware |
| --- | --- | --- |
| `global` | every request | `SecurityHeaders`, `TrustHosts`, `HandleCors`, `SpoofMethods`, `TrimStrings`, `ConvertEmptyStringsToNull` |
| `web` | each route in `routing.web` | `EncryptCookies`, `StartSession`, `PreventRequestForgery` |
| `api` | each route in `routing.api` | none |

The app middleware of a group runs after the framework middleware of that group, in list order. Route middleware runs after the group middleware.

`Middleware.append` is the only operation on a group, so removing or reordering a framework middleware in a group isn't supported yet.

The [Inertia](inertia.md) middleware goes in the `web` group the same way. `Inertia.middleware` makes it, and the example above appends it as `HandleInertiaRequests.middleware`.

<a name="excluding-middleware"></a>
### Excluding Middleware

`.without_middleware` removes one built-in middleware of the group from one route:

```roc
Route.post("/webhook", Webhooks.store!).without_middleware(PreventRequestForgery)
```

The tag is a `Middleware.BuiltIn`: `EncryptCookies`, `PreventRequestForgery`, or `StartSession`. If the CSRF check fails, `PreventRequestForgery` returns 403 with the header `X-CSRF-Error: token-mismatch`. A route without `StartSession` has no session.

A route cannot exclude an app middleware. An app middleware has no name, so the type check rejects it as an argument of `.without_middleware`.

<a name="route-middleware"></a>
## Route Middleware

A route middleware is a `Middleware.RouteBuiltIn` tag: `Authenticate`, `AuthenticateToken`, or `RedirectIfAuthenticated`. `.middleware` adds a tag to one route, and `Route.group` adds tags to a list of routes:

```roc
routes = [
	Route.group([RedirectIfAuthenticated], [
		Route.get("/login", AuthenticatedSession.create!).name("login"),
		Route.post("/login", AuthenticatedSession.store!),
	]),
	Route.group([Authenticate], [
		Route.get("/notes", Notes.index!).name("notes.index"),
	]),
].join()
```

For the order the tags run in, see the [routing documentation](routing.md#route-groups).

`Authenticate` and `RedirectIfAuthenticated` need the session. `roc check main.roc` fails for an `api` route with one of them, and for a `web` route that excludes `StartSession`:

```
The Application has 1 problem.
- api: GET /api/notes has the route middleware Authenticate, which needs the session of the web group
```

Adding an app middleware to one route isn't supported yet. If it must act on some routes only, add it to a middleware group and read `request.path()` in it.

<a name="authenticate"></a>
### Authenticate

`Authenticate` lets a request through when the visitor has a logged-in user. It sends a guest to the route named `login`, and for a `GET` request it saves the page they were trying to open as the intended page. A request that expects JSON gets 401. If the application has no route named `login`, every guest gets 401.

<a name="authenticatetoken"></a>
### AuthenticateToken

`AuthenticateToken` lets a request through when your token guard finds a user for it, such as from a bearer token. It needs no session, so it works on an `api` route, where a guest always gets 401 because every request there counts as one that expects JSON. On a `web` route, it treats a guest as `Authenticate` does. `roc check main.roc` fails for a route with `AuthenticateToken` when the application has no token guard. To write one, see the [authentication documentation](authentication.md#authenticating-api-requests).

<a name="redirectifauthenticated"></a>
### RedirectIfAuthenticated

`RedirectIfAuthenticated` lets a guest through. It sends a logged-in user to the route named `dashboard`, else to the route named `home`, else to `/`. Put it on the login and registration routes. Don't put it on an `api` route: an API client doesn't follow a redirect to a home page, and `roc check` rejects it there because it needs the session.

For the session guard and the intended page, see the [authentication documentation](authentication.md).
