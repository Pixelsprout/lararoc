# Routing

- [Introduction](#introduction)
- [Basic Routing](#basic-routing)
    - [The Route Files](#the-route-files)
    - [Available Router Methods](#available-router-methods)
    - [Route Handlers](#route-handlers)
- [Route Parameters](#route-parameters)
- [Named Routes](#named-routes)
    - [Generating URLs to Named Routes](#generating-urls-to-named-routes)
- [Route Groups](#route-groups)
    - [Middleware](#middleware)
- [Route Model Binding](#route-model-binding)
- [Fallback Routes](#fallback-routes)
- [API Routes](#api-routes)
- [Health Route](#health-route)
- [Listing Your Routes](#listing-your-routes)

<a name="introduction"></a>
## Introduction

A route connects an HTTP method and a URI to one handler. You write every route as data in the route files, so `roc check main.roc` can check the route names before the application runs. The [host](installation.md#meet-lararoc) then registers each route with Laravel Rust before it runs a command.

<a name="basic-routing"></a>
## Basic Routing

A route is a value. `Route.get` accepts a URI and a handler, and returns a `Route`:

```roc
import pf.Inertia
import pf.Route

Route.get("/about", |_request| Ok(Inertia.render("About", {})))
```

You can't add a route while the application runs. You list the routes in the `routing` field of `Application`, and the host registers them all before it runs a command.

<a name="the-route-files"></a>
### The Route Files

Routes live in `routes/Web.roc` and `routes/Api.roc`. Each file defines a type with the file's name and one `routes` list:

```roc
import pf.Laravel
import pf.Route
import ../http/handlers/Welcome as Welcome

Web := [].{
	routes : List(Route)
	routes = [
		Route.get("/", Welcome.show!),
		Route.fallback(|_request| Laravel.abort(404)).without_middleware(PreventRequestForgery),
	]
}
```

The bootstrap file `main.roc` puts each list in the `routing` field:

```roc
application : Application
application = Application.{
	routing: Application.Routing.{
		web: Web.routes,
		api: Api.routes,
		health: "/up",
	},
}
```

The list you put a route in decides which [middleware group](middleware.md#middleware-groups) it runs. Put the pages and forms a browser uses in `web`, where each route gets a session, cookies, and the forgery check. Put the routes that other programs call in `api`, which has no session and adds `/api` to the front of each URI.

<a name="available-router-methods"></a>
### Available Router Methods

The router has one function for each HTTP method:

```roc
Route.get(uri, handler!)
Route.post(uri, handler!)
Route.put(uri, handler!)
Route.patch(uri, handler!)
Route.delete(uri, handler!)
Route.any(uri, handler!)
```

`Route.any` matches every method. If a request's URI matches a route but its method doesn't, such as a `DELETE` to a URI that only has `GET` and `POST` routes, it gets a 405 Method Not Allowed response.

<a name="route-handlers"></a>
### Route Handlers

A handler is an effectful function that accepts the `Request` and returns what to send back, or a `Laravel.Error` if something fails. What it sends back is its [outcome](responses.md#handler-outcomes): an Inertia page, a redirect, or a plain response. You name the outcome in the handler's type:

```roc
show! : Request => Try(Inertia.Page, Laravel.Error)
store! : Request => Try(Redirect, Laravel.Error)
version! : Request => Try(Response, Laravel.Error)
```

The route constructor converts each outcome to a `Response`, so one `List(Route)` can hold handlers of all three kinds. For when to use each one, see [Choosing the Outcome Type](responses.md#choosing-the-outcome-type).

Put related handlers together in one file in `http/handlers`. Like a route file, it defines a type with the file's name:

```roc
import pf.Inertia
import pf.Laravel
import pf.Request

Welcome := [].{
	show! : Request => Try(Inertia.Page, Laravel.Error)
	show! = |_request| Ok(Inertia.render("Welcome", { laravelVersion: Laravel.version!() }))
}
```

A handler that does not read the request still accepts it, as `|_request|`. A short handler can be an inline lambda in the route, which needs no annotation:

```roc
Route.get("/", |_request| Ok(Redirect.route("notes.index", {})))
```

<a name="route-parameters"></a>
## Route Parameters

Put a parameter in braces in the URI. The handler reads it with `request.route`, which returns `Err(NotFound)` for a name that the route does not have:

```roc
Route.get("/users/{id}", Users.show!).name("users.show")
```

```roc
show! : Request => Try(Response, Laravel.Error)
show! = |request| match request.route("id") {
	Ok(id) => Ok(Response.json({ id: id }))
	Err(NotFound) => Laravel.abort(404)
}
```

A parameter value is always a `Str`. To find a model from a parameter, use [route model binding](#route-model-binding).

<a name="named-routes"></a>
## Named Routes

`.name` gives a route a name. A route name is a dotted string, such as `notes.show`:

```roc
Route.get("/notes/{note}", Notes.show!).name("notes.show")
```

A name is optional, and a second `.name` on the same route replaces the first.

`roc check main.roc` fails if two routes have the same name, across `web` and `api`, or if a name is empty:

```
The Application has 1 problem.
- web: GET /users and api: GET /api/users both have the name "users.index"
```

Three names have a meaning to the framework. The route named `login` is the login page, and the route named `dashboard`, else `home`, is the home page. A route with one of these names must be a `GET` or `ANY` route. For how the framework uses them, see the [authentication documentation](authentication.md).

<a name="generating-urls-to-named-routes"></a>
### Generating URLs to Named Routes

`Url.route!` builds the absolute URL of a named route. It accepts the parameters as a record, where each field fills the placeholder with the same name in the URI, such as `{id}`, and a field with no placeholder goes in the query string:

```roc
import pf.Url

user = Url.route!("users.show", { id: "5", page: "2" })?
# http://localhost/users/5?page=2
```

`Url.to!` builds the absolute URL of a path:

```roc
about = Url.to!("/about")
```

The origin of each URL comes from the request, or from `APP_URL` outside a request. If the name is unknown or a parameter is missing, `Url.route!` returns `Err(Framework(failure))`. The type check does not see a wrong name inside `Url.route!`, so a typo in the name fails at run time.

To redirect to a named route, use [`Redirect.route`](responses.md#redirecting-to-named-routes).

<a name="route-groups"></a>
## Route Groups

`Route.group` accepts a list of [route middleware](middleware.md#route-middleware) tags and a list of routes. It adds the tags to each route and returns the list:

```roc
Web := [].{
	routes : List(Route)
	routes = [
		Route.group([RedirectIfAuthenticated], [
			Route.get("/login", AuthenticatedSession.create!).name("login"),
			Route.post("/login", AuthenticatedSession.store!),
		]),
		Route.group([Authenticate], [
			Route.get("/notes", Notes.index!).name("notes.index"),
			Route.post("/notes", Notes.store!).name("notes.store"),
		]),
	].join()
}
```

`Route.group` returns a `List(Route)`, so the file builds a list of lists and calls `.join()`. Put a route that is in no group in its own list.

`Route.group` adds only middleware. URI prefixes and name prefixes for a group aren't supported yet.

<a name="middleware"></a>
### Middleware

`.middleware` adds one route middleware tag to one route:

```roc
Route.get("/profile", Profile.show!).name("profile").middleware(Authenticate)
```

A group puts its tags before the tags that a route already has, so an outer group runs first. `.middleware` adds its tag at the end. If a route gets the same tag twice, it keeps the first one.

`Authenticate` and `RedirectIfAuthenticated` need the session, so the [application check](structure.md#the-application-check) fails for an `api` route with either of them. Put the pages that need a signed-in visitor in `web`. For an `api` route, use `AuthenticateToken`, which reads a token instead of the session. For what each route middleware does, see the [middleware documentation](middleware.md#route-middleware).

<a name="route-model-binding"></a>
## Route Model Binding

`request.model!` finds the model for a route parameter. Annotate the line before it with the model type:

```roc
Route.get("/notes/{note}", Notes.show!).name("notes.show")
```

```roc
show! : Request => Try(Inertia.Page, Laravel.Error)
show! = |request| {
	note : Note
	note = request.model!("note")?
	Auth.authorize!(NotePolicy.view, note)?
	Ok(Inertia.render("Notes/Show", { note: note.to_prop() }))
}
```

`request.model!` reads the parameter, parses it as an `I64`, and finds the row with that `id`:

- If the value is not an integer, such as `/notes/abc`, the request gets 404.
- If no row has that `id`, the request gets 404.
- If the route has no parameter with that name, the request gets a 500, and the error message says which parameter.

The key is always the `id` column. A custom key, such as `{note:slug}`, and scoped bindings aren't supported yet. The request keeps the row it finds, so a second `model!` call for the same parameter and model type runs no query. If you write to the table, such as with `note.update!`, the request drops the row, so a later call finds the new one. For how a model states its table, see the [models documentation](models.md).

<a name="fallback-routes"></a>
## Fallback Routes

`Route.fallback` gives the handler for a request that matches no other route:

```roc
Route.fallback(|_request| Laravel.abort(404)).without_middleware(PreventRequestForgery)
```

The example removes `PreventRequestForgery`, so that a cross-site `POST` to an unknown URL gets 404 and not 419. A fallback route cannot have a name.

<a name="api-routes"></a>
## API Routes

The host adds the prefix `/api` to each route in `routing.api`. This route answers `GET /api/version`:

```roc
Api := [].{
	routes : List(Route)
	routes = [
		Route.get("/version", |_request| Ok(Response.json({ laravel: Laravel.version!() }))),
		Route.fallback(|_request| Laravel.abort(404)),
	]
}
```

The prefix is fixed. An `api` route has no session, so it cannot read or write the [session](session.md), render an Inertia page, or use `Authenticate`. To know the caller, add `AuthenticateToken`. It runs your token guard, which finds the user from a token that the request carries, as the [authentication documentation](authentication.md#authenticating-api-requests) shows.

<a name="health-route"></a>
## Health Route

Set `routing.health` to a path to answer health checks, such as a load balancer's probe:

```roc
routing: Application.Routing.{
	web: Web.routes,
	health: "/up",
},
```

The health route runs before any middleware. It answers `200 OK` when the application boots, and `503 Service Unavailable` when it cannot. The default is an empty string, which means no health route. If one of your `GET` routes uses the same path, the application doesn't start, because the health route would answer that path first.

<a name="listing-your-routes"></a>
## Listing Your Routes

The `route:list` command prints the method, the URI, and the name of each route:

```shell
roc main.roc route:list
```

A route with no name shows `Closure` in the name column. Add `--json` for JSON output.
