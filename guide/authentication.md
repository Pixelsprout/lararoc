# Authentication

- [Introduction](#introduction)
- [Configuration](#configuration)
    - [The Guard Provider](#the-guard-provider)
    - [Required Columns](#required-columns)
- [Protecting Routes](#protecting-routes)
    - [Redirecting Guests](#redirecting-guests)
    - [Redirecting Logged-In Users](#redirecting-logged-in-users)
    - [The Login and Home Pages](#the-login-and-home-pages)
- [Authenticating API Requests](#authenticating-api-requests)
    - [The Token Guard](#the-token-guard)
    - [Protecting API Routes](#protecting-api-routes)
- [Retrieving the Logged-In User](#retrieving-the-logged-in-user)
    - [The User ID](#the-user-id)
    - [The User Model](#the-user-model)
    - [Sharing the User With Every Page](#sharing-the-user-with-every-page)
- [Logging In](#logging-in)
    - [Attempting a Login](#attempting-a-login)
    - [Logging In a User Directly](#logging-in-a-user-directly)
    - [Redirecting to the Intended Page](#redirecting-to-the-intended-page)
- [Logging Out](#logging-out)
- [Hashing](#hashing)
    - [Hashing Passwords](#hashing-passwords)
    - [The PasswordHash Type](#the-passwordhash-type)
- [Testing Authentication](#testing-authentication)

<a name="introduction"></a>
## Introduction

An application has one session guard, which reads the session to find the logged-in user. You declare it in `main.roc`, along with the model that holds your users.

The `Auth` module holds the guard effects: `Auth.attempt!`, `Auth.login!`, `Auth.logout!`, `Auth.id!`, and `Auth.user!`. The route middleware `Authenticate` sends guests to log in, and `RedirectIfAuthenticated` sends logged-in users away from the login and register pages. An `api` route has no session, so a [token guard](#authenticating-api-requests) finds its user instead. The notes app shows the whole flow: a `Register` handler, an `AuthenticatedSession` handler for logging in and out, and a route group behind `Authenticate`.

> [!NOTE]
> `Auth.check!`, `Hash.check!`, remember me, a login throttle, password reset, and email verification aren't supported yet.

<a name="configuration"></a>
## Configuration

<a name="the-guard-provider"></a>
### The Guard Provider

Give the user model a guard provider with `Auth.provider()`, which reads the table name and the columns from the model's `table` and `parser_for`:

```roc
User := {
	id : I64,
	name : Str,
	email : Str,
	email_verified_at : Nullable(Timestamp),
	password : PasswordHash,
	remember_token : Nullable(RememberToken),
	created_at : Timestamp,
	updated_at : Timestamp,
}.{
	parser_for : _
	table = || "users"

	auth : Auth.Provider(User)
	auth = Auth.provider()
}
```

Pass the provider to `Auth.session`, and set the result as the `auth` field of the `Application` record:

```roc
application : Application
application = Application.{
	routing: Application.Routing.{
		web: Web.routes,
	},
	auth: Auth.session(User.auth),
	migrations: Migrations.all,
}
```

If you leave out the `auth` field, the application has no guard, and every auth effect fails. The error from `Auth.user!` tells you to set `auth: Auth.session(User.auth)`, and the other effects fail with the framework's error about a missing session guard.

<a name="required-columns"></a>
### Required Columns

The session guard reads four columns: `id`, `email`, `password`, and `remember_token`, and users log in with their `email`. The guard needs no other column, so add whatever else your model needs, such as `name`.

Before it runs a command, the [host](installation.md#meet-lararoc) checks that the model has all four columns. If one is missing, the application stops with a line such as:

```shell
the session guard needs the columns id, email, password, remember_token on the model of table `users`; it has no remember_token
```

The starter's users migration creates all four, with `Table.remember_token()` for the `remember_token` column:

```roc
Schema.create("users", [
	Table.id(),
	Table.string("name"),
	Table.string("email").unique(),
	Table.timestamp("email_verified_at").nullable(),
	Table.string("password"),
	Table.remember_token(),
	Table.timestamps(),
]),
```

The guard loads every column of the model and keeps the whole row for the rest of the request, so `Auth.user!` returns the full model without a second query.

<a name="protecting-routes"></a>
## Protecting Routes

<a name="redirecting-guests"></a>
### Redirecting Guests

Add the route middleware `Authenticate` to a route with `Route.group` or `.middleware`. If a guest opens the route, `Authenticate` sends them to the route named `login`, but a request that expects JSON gets a 401 instead:

```roc
Route.group([Authenticate], [
	Route.post("/logout", AuthenticatedSession.destroy!).name("logout"),
	Route.get("/notes", Notes.index!).name("notes.index"),
	Route.get("/notes/create", Notes.create!).name("notes.create"),
]),
```

For a `GET` request, `Authenticate` also saves the page's URL in the session, so after the guest logs in, `Redirect.intended` can send them back to it.

`Authenticate` needs the session, so it works only on a route in the `web` group. On an `api` route, use [`AuthenticateToken`](#protecting-api-routes) instead, because the [application check](structure.md#the-application-check) reports an `api` route that has `Authenticate`. For how route middleware runs, see the [middleware documentation](middleware.md).

<a name="redirecting-logged-in-users"></a>
### Redirecting Logged-In Users

Add `RedirectIfAuthenticated` to the register and login routes. If a logged-in user opens one of them, `RedirectIfAuthenticated` sends them to the route named `dashboard`, or to `home` if there's no `dashboard`, or to `/` if there's neither:

```roc
Route.group([RedirectIfAuthenticated], [
	Route.get("/register", Register.create!).name("register"),
	Route.post("/register", Register.store!),
	Route.get("/login", AuthenticatedSession.create!).name("login"),
	Route.post("/login", AuthenticatedSession.store!),
]),
```

<a name="the-login-and-home-pages"></a>
### The Login and Home Pages

The host finds the login page and the home page by their route names:

| Route name | Use |
| --- | --- |
| `login` | `Authenticate` and `Auth.id!` send a guest here. |
| `dashboard` | `RedirectIfAuthenticated` sends a logged-in user here. |
| `home` | Used when no route has the name `dashboard`. |

Make each of these a `GET` or `ANY` route, because the application check reports one that isn't. If no route is named `login`, a guest gets a 401 instead of a redirect.

<a name="authenticating-api-requests"></a>
## Authenticating API Requests

A mobile app, a CLI, or another service can't log in through a session, because an `api` route has none. It sends a token with each request instead, and a token guard finds the user from that token.

<a name="the-token-guard"></a>
### The Token Guard

You write the token guard as a function: it reads the request and returns the user's ID, or `Err(Guest)` if it finds no user. The proofs app keeps its tokens in an `api_tokens` table, and puts the guard on the token model:

```roc
ApiToken := {
	id : I64,
	user_id : I64,
	token : Str,
	created_at : Timestamp,
	updated_at : Timestamp,
}.{
	parser_for : _
	table = || "api_tokens"

	Fillable : { user_id : I64, token : Str }

	create! : Model.Create(ApiToken, Fillable)
	create! = Model.create!

	first_where! : Model.FirstWhere(ApiToken, _)
	first_where! = Model.first_where!

	user! : Auth.TokenUser
	user! = |request| match request.bearer_token() {
		Ok(token) => match first_where!({ token: token })? {
			Ok(found) => Ok(Ok(found.user_id))
			Err(NotFound) => Ok(Err(Guest))
		}
		Err(NotFound) => Ok(Err(Guest))
	}
}
```

`request.bearer_token()` reads the token from an `Authorization: Bearer <token>` header. The host loads the user for that ID from the session guard's table, so you add the token guard to the session guard in `main.roc`:

```roc
auth: Auth.session(User.auth).token(ApiToken.user!),
```

If no user has that ID, for example because the user was deleted, the request counts as a guest. The token guard runs before the request has a user, so an auth effect inside it fails.

> [!NOTE]
> lararoc has no token table, token creation, or token hashing yet. The proofs app stores each token as plain text, so anyone who can read the table can use the tokens.

<a name="protecting-api-routes"></a>
### Protecting API Routes

Add the route middleware `AuthenticateToken` to the routes that need a user. It runs the token guard, and needs no session, so it works on an `api` route:

```roc
Api := [].{
	routes : List(Route)
	routes = Route.group([AuthenticateToken], [
		Route.get("/me", Me.show!),
		Route.get("/notes", Notes.index!),
	])
}
```

On these routes, `Auth.id!` and `Auth.user!` return the token's user, and `Auth.authorize!` runs a policy for that user. A request with no token, or with a token that finds no user, gets 401 instead of a redirect to the login page, because every request to an `api` route counts as one that expects JSON. `Auth.login!`, `Auth.logout!`, and `Auth.attempt!` need the session, so they fail on an `api` route.

The application check reports a route with `AuthenticateToken` when the application has no token guard:

```
The Application has 1 problem.
- api: GET /api/me has the route middleware AuthenticateToken, and the app has no token guard: add one with Auth.session(...).token(...)
```

<a name="retrieving-the-logged-in-user"></a>
## Retrieving the Logged-In User

<a name="the-user-id"></a>
### The User ID

`Auth.id!` returns the ID of the logged-in user:

```roc
index! : Request => Try(Inertia.Page, Laravel.Error)
index! = |_request| {
	user_id = Auth.id!()?
	notes = Note.query()
		.filter({ user_id: user_id })
		.latest()
		.paginate!(15)?
	Ok(Inertia.render("Notes/Index", { notes: notes.map(Note.to_prop) }))
}
```

If no one is logged in, `Auth.id!` fails with the framework's unauthenticated error, which sends a browser to the login page and gives a JSON client a 401, just as `Authenticate` does. So if you forget `Authenticate` on a route, a guest still ends up at the login page.

<a name="the-user-model"></a>
### The User Model

`Auth.user!` returns the logged-in user as your model, and the type annotation tells it which model to decode. For a guest it returns `Ok(Err(Guest))` instead of failing, because many pages serve guests too:

```roc
user : Try(User, [Guest])
user = Auth.user!()?
```

`Auth.user!` decodes the row that the guard keeps, so if your model's `table()` isn't the guard table, it fails with a framework failure, and the error message gives both table names.

The auth effects need a request, so call them in a handler, an app middleware, or the Inertia `share!` function. In a command, a seeder, or the body of a feature test, they fail with a framework failure.

<a name="sharing-the-user-with-every-page"></a>
### Sharing the User With Every Page

The notes app shares the logged-in user with every Inertia page from its `HandleInertiaRequests` middleware. A user record can't be a prop, because its [`PasswordHash`](#the-passwordhash-type) has no JSON encoder. Instead, `User.to_prop` returns the visible fields, and `Nullable.from_try` turns a guest into `null`:

```roc
share! : Request => Try({ auth : { user : Nullable({ id : I64, name : Str, email : Str }) } }, Laravel.Error)
share! = |_request| {
	user : Try(User, [Guest])
	user = Auth.user!()?
	Ok({ auth: { user: Nullable.from_try(user.map_ok(User.to_prop)) } })
}
```

For more on shared props, see the [Inertia documentation](inertia.md).

<a name="logging-in"></a>
## Logging In

<a name="attempting-a-login"></a>
### Attempting a Login

`Auth.attempt!` accepts the email and the password, and logs the user in if the password matches the stored hash:

```roc
store! : Request => Try(Redirect, Laravel.Error)
store! = |request| {
	credentials : { email : Str, password : Str }
	credentials = request.validate_with!({ email: [Required, String, Email], password: [Required, String] })?
	Auth.attempt!(credentials)?
	Ok(Redirect.intended("notes.index", {}))
}
```

The record has exactly the fields `email` and `password`. If they don't match a user, `Auth.attempt!` fails with the framework's invalid input error, with "These credentials do not match our records." on `email`. The `?` stops the handler there, and the framework sends a browser back to the form with the error and the old input, or gives a JSON client a 422.

<a name="logging-in-a-user-directly"></a>
### Logging In a User Directly

`Auth.login!` logs in a user without checking a password. It accepts any record with an `id : I64` field, so you can pass the model, as the register handler does with the new user:

```roc
store! : Request => Try(Redirect, Laravel.Error)
store! = |request| {
	form : { name : Str, email : Str, password : Str }
	form = request.validate_with!({
		name: [Required, String, Max(255)],
		email: [Required, String, Email, Max(255), Unique("users", "email")],
		password: [Required, String, Min(8), Confirmed],
	})?
	user = User.create!({
		name: form.name,
		email: form.email,
		email_verified_at: Null,
		password: Hash.make!(form.password)?,
	})?
	Auth.login!(user)?
	Ok(Redirect.route("notes.index", {}))
}
```

If no user has that ID, `Auth.login!` fails with a framework failure. Each login also gives the session a new ID.

<a name="redirecting-to-the-intended-page"></a>
### Redirecting to the Intended Page

`Redirect.intended` redirects to the intended page: the page the guest was trying to open when `Authenticate` sent them to log in. If the session has no intended page, it redirects to the named route instead:

```roc
Ok(Redirect.intended("notes.index", {}))
```

The second argument holds the route parameters, in the same form that `Redirect.route` accepts. `Redirect.intended` is pure, because the host reads the intended page from the session only when it builds the response. For the other redirects, see the [responses documentation](responses.md).

<a name="logging-out"></a>
## Logging Out

`Auth.logout!` logs the user out, clears the session data, and gives the session a new ID:

```roc
destroy! : Request => Try(Redirect, Laravel.Error)
destroy! = |_request| {
	Auth.logout!()?
	Ok(Redirect.to("/"))
}
```

<a name="hashing"></a>
## Hashing

<a name="hashing-passwords"></a>
### Hashing Passwords

`Hash.make!` hashes a plain text password and returns a `PasswordHash`:

```roc
password: Hash.make!(form.password)?,
```

The hasher uses bcrypt, and the `BCRYPT_ROUNDS` variable in `.env` sets its cost factor, which the starter sets to 12.

A factory definition hashes a known password, so a test can log in with it:

```roc
definition! : () => Try(Fillable, Laravel.Error)
definition! = || Ok({
	name: Fake.name!(),
	email: Fake.unique_email!(),
	email_verified_at: Value(Timestamp.now!()),
	password: Hash.make!("password")?,
})
```

<a name="the-passwordhash-type"></a>
### The PasswordHash Type

The `password` column has the type `PasswordHash`. You get one from `Hash.make!` or by reading a row, and if you pass a `Str` as the `password` of a create, the code doesn't compile, so a plain text password can't reach the database by mistake. You can also build `PasswordHash.{ hash: ... }` directly, as a [policy test](authorization.md) does, but give it only a real hash.

A `PasswordHash` can be written to the database, but it has no JSON encoder, so a record with a `PasswordHash` field can't be a prop or a JSON response. The `remember_token` column has the type `Nullable(RememberToken)` for the same reason.

<a name="testing-authentication"></a>
## Testing Authentication

In a feature test, `acting_as` sends a request as a user, so `Auth.id!` and `Auth.user!` return that user. After the request, `assert_authenticated!` and `assert_guest!` check whether a user is logged in:

```roc
a_user_logs_in : Test
a_user_logs_in = Test.new("a user logs in", |{}| {
	user = User.factory().create!()?
	_ = Test.post("/login")
		.form({ email: user.email, password: "password" })
		.send!()
		.assert_redirect_to!("/notes")
		.assert_authenticated!()
	Ok({})
})
```

An `acting_as` user isn't stored in the session, so to test a logout, log in with a real request and then send the logout with `with_cookies_from`. For every assertion, see the [HTTP tests documentation](http-tests.md).

To test a token guard, create a token row and send it with `with_token`, which sets the `Authorization: Bearer` header:

```roc
a_token_finds_its_user : Test
a_token_finds_its_user = Test.new("a token finds its user", |{}| {
	user = User.factory().create!()?
	_ = ApiToken.create!({ user_id: user.id, token: "secret" })?
	_ = Test.request("/api/me")
		.with_token("secret")
		.send!()
		.assert_ok!()
	Ok({})
})
```
