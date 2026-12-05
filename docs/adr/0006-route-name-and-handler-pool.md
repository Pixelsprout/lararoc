# A route has a string name, and the host gives it a pooled handler type

`laravel-rust` identifies a route by the Rust type of its handler. It has no route names: `url::route(handler, params)` and the `Handler` column of `route:list` both come from that type. Roc has no reflection and cannot compare two functions, so an app cannot point at a route through its handler. A route in a Roc app therefore has an optional dotted string name, `Route.get("/", Welcome.show!).name("welcome")`, as in PHP and in the Go port. In the host, each Roc route takes one slot from a fixed pool of const generic handler functions (`roc_route::<N>`), so each route is a distinct Rust type and has a real framework identity. The host keeps a table from name to slot. We chose this because the framework then builds every URL by its own rules, and because the Rust port's mechanism has no Roc form.

## Considered options

- **A tag name**, `.name(Welcome)`. Rejected: an open tag union gives no more compile-time safety than a string, and it has no dotted form.
- **No identity.** Rejected: `route:list` then prints `Closure` for every route, and the auth pages need a redirect target.
- **The `Route` value as the identity.** Rejected: a handler file cannot import the routes file that imports it.
- **A host table from name to URI, with placeholder substitution in the host.** No route limit. Rejected: the host would reimplement optional parameters, domains, and signed URLs, and the host must wrap `laravel-rust`, not reimplement it.
- **One closure type for all Roc routes**, as in the walking skeleton. Rejected: one identity for all routes.

## Consequences

- An app has a maximum number of routes, fixed when the platform is built. The first value is 1,024. The Application check reports an app that has more.
- A name is unique in the app, across `web` and `api`, and is not empty. A second `.name(..)` on one route replaces the first. A fallback route cannot have a name. The Application check owns these rules and names the route in the message, so `roc check` reports them.
- The host replaces the `route:list` command. It prints `Method | URI | Name`. A Roc route shows its name, or `Closure` when it has none. A framework route shows its handler path. `--json` keeps the framework fields and adds `name`.
- `Url.route!(name, params)` returns `Try(Str, Error)` and `Url.to!(path)` returns the absolute URL of a path. Both are effects because the origin comes from the request or from `APP_URL`. `Redirect.route(name, params)` is pure, and the host resolves it when it converts the response.
- The parameters are a plain record, the same form as Inertia props. A field that matches no placeholder becomes a query string value. An unknown name or a missing parameter is `Framework(Laravel.Failure)`.
- A typing error in a name is a failure at run time, not a compile error. An app can keep its names in one module of constants.
- The auth pages can use the same pooled identity.
- `prototype/route-identity/` holds the check of the pool.
