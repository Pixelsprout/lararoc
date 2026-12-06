# Route middleware is a built-in tag, and the auth pages come from route names

The notes app puts `Authenticate` on its note routes and `RedirectIfAuthenticated` on its register and login routes. The platform adds a second closed union, `Middleware.RouteBuiltIn : [Authenticate, RedirectIfAuthenticated]`. `Route.middleware(route, tag)` adds one tag to one route. `Route.group(tags, routes)` is a pure Roc function that adds the tags to each route of a list and returns the list. The host attaches each tag to the route slot with `laravel-rust` `Route::middleware`. The host marks the route named `login` as the login page, and the route named `dashboard`, else `home`, as the home page, so the app writes no mark. We chose a second union because `laravel-rust` `without_middleware` removes only group middleware: with one union, `without_middleware(Authenticate)` would compile and do nothing, and `.middleware(StartSession)` would run the session twice. We chose route names because Laravel finds these pages by the same names.

## Considered options

- **One union for exclusion and for route middleware.** Rejected: two wrong calls compile and fail silently at run time.
- **App middleware on a route.** Rejected for now: it needs the identity design that ADR 0004 defers, and the notes app uses only built-in middleware.
- **An explicit mark, such as `Route.login_page()`.** Rejected: Laravel has no such call, and the route name already says it.
- **A group with a prefix and a name prefix.** Rejected for now: the notes app needs neither. A later `Route.prefix` is a new function and does not change `Route.group`.

## Consequences

- A group puts its tags before the tags that a route already has, so an outer group runs first. `Route.middleware` adds its tag at the end. Roc removes a duplicate tag and keeps the first, as Laravel `unique()` does. `laravel-rust` does not remove duplicates.
- Route middleware runs after the group middleware, so `StartSession` runs before `Authenticate`.
- The Application check reports a route with `Authenticate` or `RedirectIfAuthenticated` and no session: an `api` route, or a web route that excludes `StartSession`.
- The Application check reports a route named `login`, `dashboard`, or `home` that is not a `GET` or `ANY` route.
- An app with `Authenticate` and no `login` route is valid. A guest gets the `laravel-rust` 401.
- The marks use the doc-hidden `AuthConfig::__page`. A later `laravel-rust` version can change it.
