# One handler type with a closed error union

ADR 0024 changes the success type: a handler states its outcome type, and the route constructor converts it to `Response`. The error union part stays.

`laravel-rust` accepts a handler with any number of extractor arguments, any `IntoResponse` return type, and any error type. A Roc route list needs one element type, so every handler is `Request => Try(Response, Error)`. `Error` is a closed tag union alias that the platform owns: `Abort(U16)` plus one tag per subsystem. We chose the alias because it is the only form on Roc 0.1.0 that lets `?` pass a hosted effect's narrower error union through with no conversion.

## Considered options

- **Bare `Response` return.** No `Ok(...)` wrapper on a trivial handler. Rejected: `?` then does not work on a hosted effect, and every real handler calls one.
- **Nominal `Error` type.** Lets the platform add tags without breaking an exhaustive match. Rejected: a bare `?` fails to compile against a nominal type, so each call needs `? Error.from`.
- **Open error union.** Lets an app's own error tag leave a handler. Rejected: all handlers in one list must agree on one type, and the host must know every tag to map it to a response.

## Consequences

- An app converts its own error tag where it occurs: `reserve!(id) ? |OutOfStock| Abort(409)`.
- A new subsystem tag is a breaking change for an app that matches on every tag of `Error`.
- A handler that ignores the request still takes it: `|_request|`.
