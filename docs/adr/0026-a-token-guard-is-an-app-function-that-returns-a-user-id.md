# A token guard is an app function that returns a user id

An `api` route has no session, so the session guard of ADR 0019 cannot find its user, and the Application check rejects `Authenticate` there. A mobile app, a CLI, or another service needs a JSON API that knows its caller. Laravel Rust protects such a route with `Authenticate::via::<G>()`, where `G` implements `RequestGuard`. Laravel Go does the same with `auth.Via(..)`. Laravel itself has `Auth::viaRequest`, a closure that returns the user of a request. The platform adds a token guard: the app writes a function of the type `Request => Try(Try(I64, [Guest]), Laravel.Error)`, which reads the request, such as `request.bearer_token()`, and returns the id of a row of the session guard's table. The bootstrap file declares it with `auth: Auth.session(User.auth).token(ApiToken.user!)`. A third route middleware tag, `AuthenticateToken`, runs it. The host registers one `RequestGuard`, `RocTokens`, whose user type is the session guard's `RocUser`. It calls the token guard through the provided function `roc_guard`, then loads the row by id. Laravel Rust gives that user to `Auth<RocUser>` on the route, so `Auth.id!` and `Auth.user!` read it as they read a session login. We chose an app function because the host has one fixed guard type, and one host guard that calls back into Roc needs no type pool. We chose a user id because the app looks up a token row, which holds the user id, and the host already loads a guard row by id for `Auth.login!`.

## Considered options

- **A built-in token table, as Sanctum's personal access tokens.** Rejected for now: it needs a platform migration, a model, token creation, and hashing. An app can build it on the token guard, and a later platform version can ship it as a ready token guard.
- **A small pool of request guard types, one for each app guard.** Rejected: an app needs one token guard, as Laravel apps use one API guard. A pool adds a limit and a check for no gain.
- **Let `Authenticate` run the token guard on an `api` route.** Rejected: the same tag would mean two guards, and an `api` route that meant the session would pass the check. Neither sibling framework does this.
- **Return the user model from the token guard.** Rejected: the host must then encode the row back into cells. The id costs one query by primary key, as Sanctum loads the token and then its user.
- **A token guard with no session guard.** Rejected for now: `RocUser` needs the guard table and its columns. An API-only app declares the session guard for its users table.

## Consequences

- `Middleware.RouteBuiltIn` is `[Authenticate, AuthenticateToken, RedirectIfAuthenticated]`. `AuthenticateToken` needs no session, so a route in either group can have it.
- The Application check reports a route with `AuthenticateToken` when the app has no token guard. `Auth.none.token(..)` keeps no token guard, because `Auth.none` has no guard table, so the message names `Auth.session(...).token(...)`. It still reports `Authenticate` and `RedirectIfAuthenticated` on a route with no session. `RedirectIfAuthenticated` has no meaning on an `api` route, because an API client follows no redirect to a home page.
- A guest on an `AuthenticateToken` route gets the response of `Authenticate`. Laravel Rust treats every request to an `api` route as one that expects JSON, so a guest there always gets 401. On a `web` route, a browser guest goes to the route named `login`.
- An id with no row, such as the id of a deleted user, is a guest.
- The token guard runs with no request parts, so an `Auth` effect inside it fails as `Framework(failure)` and cannot run the guard again.
- `Auth.authorize!` works on an `AuthenticateToken` route, because it reads the user through `Auth.user!`. `Auth.login!`, `Auth.logout!`, and `Auth.attempt!` need the session, so they fail on an `api` route.
- The platform has no SHA-256 effect, so the proofs app stores the plain token, as Laravel's `token` driver does by default with `hash => false`. A later `Hash` effect lets an app store a digest.
- `Request.bearer_token` reads the `Authorization` header as Laravel Rust `bearer_token` does: the scheme matches in any case. `Test.Call.with_token` sends the header, as Laravel `withToken` does.
- `Reply` has two more tags, `UserId(I64)` and `Guest`, for the reply of `roc_guard`.
