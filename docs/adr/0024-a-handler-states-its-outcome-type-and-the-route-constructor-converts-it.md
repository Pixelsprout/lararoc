# A handler states its outcome type and the route constructor converts it

ADR 0002 gave every handler the type `Request => Try(Response, Error)`. That type does not tell the reader what the handler does. The Rust port states the outcome in the signature (`async fn show() -> Page`). Now a handler returns `Try(out, Laravel.Error)`, and `out` is `Inertia.Page`, `Redirect`, or `Response`. Each of these three types has a `to_response` method. The route constructors (`get`, `post`, `put`, `patch`, `delete`, `any`, `fallback`) accept any `out` that has `to_response`. Each constructor wraps the handler in a function that calls `to_response` on the success value. The stored `Route.handler` keeps the one type `Request => Try(Response, Laravel.Error)`, so one `List(Route)` holds handlers of all outcome types. The closed error union of ADR 0002 does not change.

## Considered options

- **An alias `Page : Response`.** It reads well. Rejected: an alias is structural, so a redirect type-checks as a `Page`.
- **A phantom parameter `Response(kind)`.** Rejected: it changes `Middleware`, `Next`, and `Reply`, and it gives no more than the chosen option.
- **A separate constructor `Route.page(..)`.** It needs no `where` clause. Rejected: the routes file must then repeat what the handler type already states.

## Consequences

- `Inertia.render` returns an `Inertia.Page`. `Redirect.to`, `Redirect.route`, and `Redirect.intended` return a `Redirect`.
- `Page` and `Redirect` hold a `Response`. Their `status`, `header`, and `flash` methods forward to the `Response` methods, so the header and page flash rules have one copy.
- `Page` and `Redirect` are pure data (ADR 0001). A pure test calls `to_response` and reads the result.
- A handler with two outcomes (a page or a redirect) returns `Response` and calls `to_response` in each branch. The Rust port has the same limit.
- `Laravel.abort` keeps the success type `Response`. A generic success type leaves `out` unresolved in `Route.fallback(|_request| Laravel.abort(404))`. A `Page` or `Redirect` handler returns `Err(Abort(404))`.
- The public alias `Route.Handler` takes the outcome type as a parameter: `Route.Handler(out)`.
- `Response.inertia` and the `Response.redirect_*` constructors stay public, because `Inertia` and `Redirect` are other modules. An app uses `Inertia.render` and `Redirect` instead.
- Middleware (`Middleware.new`, `Next.run!`) stays on `Response`. The host ABI does not change, because the conversion occurs in Roc before `Reply.from_response`.
