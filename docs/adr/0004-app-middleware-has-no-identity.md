# App middleware has no identity

`laravel-rust` identifies a middleware by its Rust type, so `without_middleware::<M>()` can exclude any middleware, built-in or app-authored. The host has one Rust type for all Roc middleware, and Roc cannot compare two values that hold a function. So the platform has two types: an opaque `Middleware` for the items of a middleware group, made by `Middleware.new(handle!)` or `Inertia.middleware({ share! })`, and a closed tag union `Middleware.BuiltIn` for `without_middleware`. An app can exclude a built-in middleware from a route and cannot exclude an app middleware. We chose this because `example-app` excludes only `PreventRequestForgery`, and because the wrong call is then a compile error and not a failure at start.

## Considered options

- **One union for built-in tags and app functions.** One type for lists and for exclusion. Rejected: `without_middleware(ExampleMiddleware.middleware)` compiles, and the host can only reject it at start.
- **A name on every app middleware.** `Middleware.new("example_middleware", handle!)` with a host-side resolver per route. Rejected: a string identity that the app must keep unique, for a feature that `example-app` does not use.
- **App-defined tags as a type parameter.** `Middleware(name)` compiles on Roc 0.1.0. Rejected: the parameter spreads to `Route` and `Application`, and it is untested across the host boundary.

## Consequences

- A middleware body is `Request, Next => Try(Response, Error)` and continues with `next.run!(request)`, which returns a plain `Response`. A downstream error arrives as a response with an error status.
- A response that returns from `next.run!` can be host-backed. A middleware can read and change its status and headers and cannot read its body.
- Exclusion of an app middleware and app middleware on a route need an identity design first. A name-based `is_eq` on a nominal type is the known route. A built-in middleware on a route needs no identity (ADR 0018).
