# Glossary

**Platform**
The Roc package that an app builds on. It contains the host and the Roc modules that an app imports.

**Host**
The Rust part of the platform. It wraps `laravel-rust` and calls into the app.

**App**
A web application that a developer authors in Roc on the platform. An app contains no Rust.

**Hosted effect**
An effectful Roc function (name ends in `!`) that the host implements.

**Application**
The pure value in the bootstrap file that describes the whole app. The host builds the Laravel application from it.

**App as data**
A design in which the app gives the host one Application and runs no code at start. The host is the only driver.

**Dispatch function**
A platform function that the host calls to run one app function by index.

**Fidelity rule**
A Laravel convention that an app must keep so that it still feels like Laravel.

**Walking skeleton**
The original, smallest app that proved the approach: it answers `GET /api/version` and renders the Inertia `Welcome` page.

**Shared conventions**
The Laravel conventions that both the Rust port and the Go port kept. The fidelity rules treat them as fixed.

**Bootstrap file**
The one file in an app that defines the Application: routing, middleware, auth, and every registration list.

**App root**
The directory that holds the bootstrap file and every other file of an app. A developer runs commands from it.

**Handler**
An effectful function in an app that takes one Request and returns an outcome or an error. A route names one handler.

**Outcome**
The value that a handler returns when it succeeds: an Inertia Page, a Signals page, a Redirect, or a Response. The handler's type names it.
_Avoid_: result (a result includes the error)

**Route name**
The optional dotted string that identifies one route, such as `users.show`. An app builds the URL of a route from its route name.

**Request**
The immutable value that describes one HTTP request. A handler reads its fields with pure accessors. A hosted effect reads the body bytes.

**Response**
The pure value that describes one HTTP response. Every outcome becomes a Response, and the host turns the Response into the HTTP response.

**Page**
The outcome that renders one Inertia page: a component name and its props.
_Avoid_: view, Inertia response

**Signals page**
An outcome that gives the browser an HTML document with a mount point for a Roc Signals app.

**Signals port**
A named, typed connection between the Roc Signals app and JavaScript. The port specifies how the two exchange values.

**Shared application contract**
The Roc types and codecs that the App and its frontend compile from the same source. The App chooses the HTTP transport for those values.

**Redirect**
The outcome that sends the browser to another URL: a path, a named route, or the intended page.

**Subsystem**
A platform module of hosted effects for one Laravel service, such as `DB`, `Session`, or `Auth`. It is the only way an app reaches a framework service.

**Section**
One named group of config values. A framework section belongs to Laravel, such as `app`, `cors`, or `database`. An app-owned section belongs to the app, such as `sentry`.

**Env**
The immutable set of environment variables that the host reads one time at start, from the process and from `.env`. A section is a pure function of the Env.

**Middleware**
A value in a middleware group that runs around the handler. It can stop the request or change the response.

**App middleware**
A middleware that the app authors as a `handle!` function.

**Built-in middleware**
A middleware that Laravel provides, such as `PreventRequestForgery`. An app names one by tag.

**Route middleware**
A built-in middleware that one route or one route group adds, such as `Authenticate`. It runs after the middleware group.

**Middleware group**
One of `global`, `web`, or `api`. The bootstrap file lists the operations on each group.

**Next**
The value that a middleware uses to continue the request toward the handler.

**Roc thread**
The thread on which the host runs one call into the app. A hosted effect runs on the Roc thread of its caller.

**Unit of work**
One request or one console command. Each has one Laravel context, and every hosted effect inside it uses that context. A listener runs inside the unit of work that dispatched its event.

**Failure**
The opaque value for a framework error that occurred inside a hosted effect. An app can pass it up and cannot read it.

**Props**
The record that a handler gives to a page. Each field becomes one value that the page component reads.

**Shared props**
The props that the Inertia middleware adds to every page.

**Error page**
The page component that shows an HTTP error inside the app's own layout.

**Nullable**
A value that is present or is null. A page reads it as the value or `null`.

**Session**
The key and value store that Laravel keeps for one visitor across requests. Only a request in the `web` middleware group has a session.

**Flash**
To store a session value for the current request and the next request only.

**Page flash**
One-time data for the next rendered page. It is outside the props and the browser history does not keep it. The notes app sends its toast this way.
_Avoid_: flash (for this meaning), toast prop

**Command**
A named task that a developer or the schedule runs from the command line, such as `inspire`. An app command is a command that the app authors; a framework command is a command that Laravel provides, such as `serve` or `migrate`.

**CLI**
The Roc program that a developer installs as `lararoc`. It creates an app, runs the dev processes of an app, and runs a command from any directory of an app. It is not part of the platform.

**Dev process**
A process that the CLI runs beside the server while a developer works on an app, such as the Vite development server. An app lists its dev processes in `Procfile.dev`.
_Avoid_: frontend process, watcher

**Console**
The subsystem through which a command writes output to the terminal.

**Schedule**
The list in the bootstrap file that says which commands run automatically, and how often.

**Application check**
The pure platform function that finds every rule that an Application breaks. It runs when the compiler checks the app and again at start.

**Start check**
A check that the host makes at start, because it needs Laravel or the Env.

**Migration**
A named list of schema operations that changes the database one time.

**Schema operation**
One change to the database structure, such as the creation of a table.

**Model**
A named type in an app that describes one row of one database table, such as `User` for the `users` table. A model states its table.

**Model verb**
An effect that reads or writes rows of one model, such as `find!` or `create!`.

**Forwarding entry**
The two lines in a model that give the model one model verb.

**Route model binding**
Finding the model that one route parameter names, such as the note in `/notes/{note}`. A key that names no row gives 404. The request finds each bound model once, and forgets it after a write to its table.

**Query chain**
A description of which rows of one model to read or change, built one step at a time. Nothing reaches the database until a model verb ends the chain.
_Avoid_: query builder, scope

**Paginator**
One page of rows plus the counts and links that describe the other pages. A model verb at the end of a query chain gives it.
_Avoid_: page (a page is an Inertia page), pagination result

**Fillable columns**
The columns that a create accepts. A model states them on its `create!` forwarding entry.

**Row**
One result of a query as a plain record. A row has no name and no table of its own.

**Hidden column**
A column of a model that must never reach a page, such as `password`.

**Factory**
A value that makes rows of one model with fake data, for a seeder or a test. A model states its factory.

**Definition**
The function of a factory that gives the default value of each fillable column.

**State**
A change that a factory applies to the result of its definition, such as `unverified`.

**Fake value**
A random but plausible value for a column, such as a name or an email address.

**Seeder**
The one function in an app that fills the database with rows. `db:seed` and `migrate --seed` run it.

**Session guard**
The part of Laravel that knows which user a visitor is, from the session. An app declares one session guard and names the model that holds its users.

**Token guard**
The function in an app that finds the user of a request from a token that the request carries, such as a bearer token. The route middleware `AuthenticateToken` runs it.
_Avoid_: request guard (the laravel-rust name for the host part)

**Logged-in user**
The user that the session guard or the token guard finds for one request.
_Avoid_: current user, authenticated user

**Guest**
A visitor with no logged-in user.

**Intended page**
The page that a guest asked for before the app sent them to the login page. A login returns them to it.

**Policy**
The pure functions in an app that decide whether the logged-in user may do an action on one model.
_Avoid_: gate, permission

**Ability**
One function of a policy, named for one action, such as `view` or `update`.

**Authorize**
To run one ability for the logged-in user, and refuse the request with 403 when the ability denies.

**Event**
A named value that an app dispatches to say that something happened, such as `ExampleEvent`. An event states its name.

**Listener**
An effectful function in an app that runs when one event is dispatched. The bootstrap file lists each listener.

**Dispatch**
To send one event to every listener of that event.

**Log**
The subsystem through which an app writes a message and its fields to the application log.

**Channel**
A named stream of broadcast messages that a browser can subscribe to. A private channel has an authorize function that accepts or refuses one subscription.

**Pure test**
A test that needs no host. It checks a pure value of the app, such as a section or the props of a model.

**Feature test**
A named test that sends a request through the host to the app and asserts on the response. Each feature test runs on its own test database, and the host discards its changes.

**Assertion**
A check that a feature test makes on a response. A failed assertion fails the test, and the test continues to its end.

**Page check**
A check that a feature test makes on the Inertia page of a response, such as its component or the value at a prop path.

**Rule set**
The rules for each input field, keyed by field name. An input type states them, or a handler passes them inline. A request passes when every field obeys its rules.

**Built-in rule**
A rule that Laravel provides, such as `Required` or `Max(255)`. An app names one by tag.

**App rule**
A rule that an app writes as a pure function of one field's value. It gives the message when the value fails.
_Avoid_: closure rule, custom rule

**Input type**
A named record type in an app that describes one form: its validated fields, its rule set, and who may submit it, such as `StoreNote`.
_Avoid_: form request, request class

**Validated input**
The input fields that have rules, read after a request passes its rule set. Fields with no rule are not part of it.

**Old input**
The input of a request that failed its rule set. The framework flashes it for the next request, without the password fields.
_Avoid_: old values, previous input
