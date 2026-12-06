# The guard keeps the whole user row, and a guest leaves as unauthenticated

The notes app logs a user in, logs a user out, registers a user, and reads the logged-in user in a handler and in the Inertia share. The platform adds `Auth.attempt!`, `Auth.login!`, `Auth.logout!`, `Auth.id!`, `Auth.user!`, and the pure `Redirect.intended`. `Auth.id!` gives a guest the `laravel-rust` `unauthenticated()` error as `Framework(failure)`, so a browser goes to the login page and a JSON client gets 401, as `Authenticate` does. `Auth.user!` returns `Try(Try(a, [Guest]), Laravel.Error)`, because a guest is normal in the share. The host guard loads every column of the `Auth.provider()` list and keeps the row, so `Auth.user!` decodes the full model with no second query. We chose the unauthenticated error because a route that forgets `Authenticate` then still behaves as Laravel does. We chose the whole row because Laravel `auth()->user()` is the full model.

## Considered options

- **`Abort(401)` for a guest in `Auth.id!`.** Rejected: a browser gets a bare 401 page with no redirect and no intended page.
- **`Try(Try(I64, [Guest]), Laravel.Error)` for `Auth.id!`.** Rejected: every handler behind `Authenticate` unwraps a guest that cannot occur.
- **A second query by id in `Auth.user!`.** Rejected: one more query on each page, because the share runs on each Inertia page.
- **`Auth.login_using_id!(id)`.** Rejected: Breeze calls `Auth::login($user)`. `Auth.login!` reads the id from `{ id : I64, ..others }`, as ADR 0016 does.
- **Laravel `redirect()->intended(url)`.** Rejected: the Rust port takes a handler and its parameters, so `Redirect.intended` takes a route name and parameters (principle 2).

## Consequences

- The guard still needs only `id`, `email`, `password`, and `remember_token`. Every other column, such as `name`, belongs to the app's model.
- `Auth.user!` takes its type from the annotation. If the type's `table()` is not the guard table, it fails as `Framework(failure)`.
- `Auth.attempt!` takes the closed record `{ email : Str, password : Str }` and returns `{}`. A mismatch leaves as `Framework(failure)` with the `InvalidInput` on `email`, so the handler has no branch for it.
- An `acting_as` user in a feature test is the logged-in user for `Auth.id!` and `Auth.user!`.
- Each auth effect fails as `Framework(failure)` outside a request, such as in a command or a seeder.
- `Redirect.intended` reads the session key `url.intended`. `laravel-rust` keeps that key `pub(crate)`, so a host test fixes the literal.
- `Auth.check!` and `Hash.check!` do not exist yet. The `current_password` rule is the first reason to add them.
