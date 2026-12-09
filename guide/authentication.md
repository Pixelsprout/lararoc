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

An application has one session guard. The session guard finds the logged-in user of a request from the session, as Laravel's `web` guard does. You declare the guard in `main.roc` and name the model that holds your users.

The `Auth` module holds the guard effects: `Auth.attempt!`, `Auth.login!`, `Auth.logout!`, `Auth.id!`, and `Auth.user!`. The route middleware `Authenticate` and `RedirectIfAuthenticated` keep guests and logged-in users on the correct pages. An `api` route has no session, so it finds its user with a [token guard](#authenticating-api-requests) instead. The notes app follows the Laravel Breeze shape: a `Register` handler, an `AuthenticatedSession` handler, and an `Authenticate` route group.

> [!NOTE]
> `Auth.check!`, `Hash.check!`, remember me, a login throttle, password reset, and email verification are not supported yet.

<a name="configuration"></a>
## Configuration

<a name="the-guard-provider"></a>
### The Guard Provider

The user model states its guard provider with `Auth.provider()`. The provider reads the table and the columns of the model from its `parser_for` and its `table`:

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

The `auth` field of the `Application` record takes the session guard. Pass the provider to `Auth.session`:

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

If you leave out the `auth` field, the application has no guard. An auth effect in that application fails. `Auth.user!` gives a message that names `auth: Auth.session(User.auth)`. The other effects give the framework message about a missing session guard.

<a name="required-columns"></a>
### Required Columns

The session guard reads the columns `id`, `email`, `password`, and `remember_token`. The login field is `email`. Every other column, such as `name`, belongs to your model.

The host checks the provider at start. If the model has no field for one of the four columns, the application stops with a line such as:

```shell
the session guard needs the columns id, email, password, remember_token on the model of table `users`; it has no remember_token
```

The users migration of the starter makes the four columns. `Table.remember_token()` adds the `remember_token` column:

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

The guard loads every column of the model and keeps the whole row for the request. So `Auth.user!` returns the full model with no second query.

<a name="protecting-routes"></a>
## Protecting Routes

<a name="redirecting-guests"></a>
### Redirecting Guests

Add the route middleware `Authenticate` to a route with `Route.group` or `.middleware`. A guest that requests the route goes to the route named `login`. A request that expects JSON gets 401:

```roc
Route.group([Authenticate], [
	Route.post("/logout", AuthenticatedSession.destroy!).name("logout"),
	Route.get("/notes", Notes.index!).name("notes.index"),
	Route.get("/notes/create", Notes.create!).name("notes.create"),
]),
```

For a `GET` request, `Authenticate` keeps the URL that the guest asked for in the session. After a login, `Redirect.intended` sends the user back to it.

`Authenticate` needs the session, so it works only on a route in the `web` group. The application check reports an `api` route with `Authenticate`, and an `api` route uses [`AuthenticateToken`](#protecting-api-routes) instead. The [middleware documentation](middleware.md) describes the route middleware.

<a name="redirecting-logged-in-users"></a>
### Redirecting Logged-In Users

Add `RedirectIfAuthenticated` to the register and login routes. A logged-in user that requests one of them goes to the route named `dashboard`, else to the route named `home`, else to `/`:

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

The host finds the login page and the home page by route name. You write no other mark:

| Route name | Use |
| --- | --- |
| `login` | `Authenticate` and `Auth.id!` send a guest here. |
| `dashboard` | `RedirectIfAuthenticated` sends a logged-in user here. |
| `home` | Used when no route has the name `dashboard`. |

The application check reports a route named `login`, `dashboard`, or `home` that is not a `GET` or `ANY` route. If no route has the name `login`, a guest gets 401 and no redirect.

<a name="authenticating-api-requests"></a>
## Authenticating API Requests

A mobile app, a CLI, or another service can't log in through a session, because an `api` route has none. It sends a token with each request instead, and a token guard finds the user from that token.

<a name="the-token-guard"></a>
### The Token Guard

The token guard is a function that you write, like the closure that Laravel's `Auth::viaRequest` takes. It reads the request and returns the ID of the user, or `Err(Guest)` when the request names no user. The proofs app keeps its tokens in an `api_tokens` table, and puts the guard on the token model:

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

`request.bearer_token()` reads the token of an `Authorization: Bearer <token>` header. The ID must be a row of the session guard's table, so you declare the token guard on the session guard in `main.roc`:

```roc
auth: Auth.session(User.auth).token(ApiToken.user!),
```

The host loads the user row by that ID. An ID with no row, such as the ID of a deleted user, counts as a guest. The token guard runs before the request has a user, so an auth effect inside it fails.

> [!NOTE]
> lararoc has no token table, token creation, or token hashing yet. The proofs app stores the plain token, as Laravel's `token` driver does by default.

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

On these routes, `Auth.id!` and `Auth.user!` return the token's user, and `Auth.authorize!` runs a policy for that user. A request with no token, or with a token that finds no user, gets 401. Every request to an `api` route counts as one that expects JSON, so it never goes to the login page. `Auth.login!`, `Auth.logout!`, and `Auth.attempt!` need the session, so they fail on an `api` route.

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

For a guest, `Auth.id!` fails with the framework's unauthenticated error. A browser goes to the login page and a JSON client gets 401, as with `Authenticate`. So a route that forgets `Authenticate` still sends a guest to log in.

<a name="the-user-model"></a>
### The User Model

`Auth.user!` returns the logged-in user as your model. The annotation selects the model type. A guest is `Err(Guest)` inside the `Ok`, because a guest is a normal case on many pages:

```roc
user : Try(User, [Guest])
user = Auth.user!()?
```

`Auth.user!` decodes the row that the guard keeps. If the model's `table()` is not the guard table, the effect fails with a framework failure.

Each auth effect runs in a handler, an app middleware, or the Inertia `share!` function. In a command, a seeder, or a feature test body, each auth effect fails with a framework failure.

<a name="sharing-the-user-with-every-page"></a>
### Sharing the User With Every Page

The notes app shares the logged-in user with every Inertia page from its `HandleInertiaRequests` middleware, as Breeze does. A user model has hidden columns, so it cannot be a prop. `User.to_prop` returns the visible fields, and `Nullable.from_try` turns a guest into `null`:

```roc
share! : Request => Try({ auth : { user : Nullable({ id : I64, name : Str, email : Str }) } }, Laravel.Error)
share! = |_request| {
	user : Try(User, [Guest])
	user = Auth.user!()?
	Ok({ auth: { user: Nullable.from_try(user.map_ok(User.to_prop)) } })
}
```

The [Inertia documentation](inertia.md) describes shared props.

<a name="logging-in"></a>
## Logging In

<a name="attempting-a-login"></a>
### Attempting a Login

`Auth.attempt!` takes the email and the password. It checks the password against the stored hash and logs the user in:

```roc
store! : Request => Try(Redirect, Laravel.Error)
store! = |request| {
	credentials : { email : Str, password : Str }
	credentials = request.validate_with!({ email: [Required, String, Email], password: [Required, String] })?
	Auth.attempt!(credentials)?
	Ok(Redirect.intended("notes.index", {}))
}
```

The record has exactly the fields `email` and `password`. A mismatch fails as the framework's invalid input error with "These credentials do not match our records." on `email`. A browser goes back with the error and the old input. A JSON client gets 422. The handler has no branch for a mismatch. The `?` passes the failure up.

<a name="logging-in-a-user-directly"></a>
### Logging In a User Directly

`Auth.login!` logs in the user row with an ID, as Laravel's `Auth::login($user)` does. It takes any record with an `id : I64` field, so you can pass the model. The register handler logs in the new user:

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

An ID with no row fails with a framework failure. A login gives the session a new ID.

<a name="redirecting-to-the-intended-page"></a>
### Redirecting to the Intended Page

`Redirect.intended` returns a redirect to the intended page. This is the page that the guest asked for before `Authenticate` sent them to log in. If the session holds no intended page, the redirect goes to the named route:

```roc
Ok(Redirect.intended("notes.index", {}))
```

The second argument holds the route parameters, as `Redirect.route` takes them. `Redirect.intended` is pure. The host reads the intended page from the session when it builds the response. The [responses documentation](responses.md) describes the other redirects.

<a name="logging-out"></a>
## Logging Out

`Auth.logout!` logs the user out. It clears the session data and gives the session a new ID:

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

`Hash.make!` hashes a plain text password with the framework hasher. It returns a `PasswordHash`:

```roc
password: Hash.make!(form.password)?,
```

The hasher uses bcrypt. The `BCRYPT_ROUNDS` variable in `.env` sets the cost. The starter sets `BCRYPT_ROUNDS=12`.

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

`PasswordHash` is the column type of the `password` column. `Hash.make!` creates a `PasswordHash` from a plain text password, and a row read gives one. A `Str` in the `password` field of a create is a compile error, so a create cannot store a plain `Str` by mistake. Code can also build `PasswordHash.{ hash: ... }` directly, as a [policy test](authorization.md) does. Give it only a real hash.

A `PasswordHash` writes to the database and has no JSON encoder. A record with a `PasswordHash` field cannot be a prop or a JSON response. The `remember_token` column has the type `Nullable(RememberToken)` for the same reason.

<a name="testing-authentication"></a>
## Testing Authentication

A feature test sends a request as a user with `acting_as`. That user is the logged-in user for `Auth.id!` and `Auth.user!`. `assert_authenticated!` and `assert_guest!` check the guard after the request:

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

An `acting_as` user is not in the session. To test a logout, log in with a real request and send the logout with `with_cookies_from`. The [HTTP tests documentation](http-tests.md) describes each assertion.

To test a token guard, create a token row and send it with `with_token`, which sets the `Authorization: Bearer` header as Laravel's `withToken` does:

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
