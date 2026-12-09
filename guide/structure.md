# Directory Structure

- [Introduction](#introduction)
- [The Root Directory](#the-root-directory)
    - [File Naming Rules](#file-naming-rules)
- [The Bootstrap File](#the-bootstrap-file)
    - [Application Fields](#application-fields)
- [The Application Check](#the-application-check)
    - [Checks When a Command Runs](#start-checks)

<a name="introduction"></a>
## Introduction

A lararoc application has a similar directory layout to a Laravel application, but the `app/` folders move to the root and Roc files replace the PHP classes. The bootstrap file, `main.roc`, names each route list, middleware, command, migration, listener, and test that the application uses.

<a name="the-root-directory"></a>
## The Root Directory

A full application has these entries at its root:

```
main.roc                  the bootstrap file
routes/                   Web.roc, Api.roc, Channels.roc
http/handlers/            one file for each group of handlers
http/middleware/          one file for each middleware
http/requests/            one file for each input type
config/                   one file for each config section
console/                  one file for each command
models/                   one file for each model
policies/                 one file for each policy
events/                   one file for each event
listeners/                one file for each group of listeners
database/migrations/      one M<timestamp>_<name>.roc file for each migration, and Migrations.roc
database/seeders/         DatabaseSeeder.roc, the seeder
tests/                    one file for each group of feature tests, and Tests.roc
resources/                the front-end source, and the root view, views/app.html
public/                   static files, and the built assets
storage/                  logs and other files the application writes
package.json  vite.config.ts  tsconfig.json  the front-end build
.env  .env.example  .env.testing
```

Keep these in mind as you work with the layout:

- You only need the directories your application uses. The [notes app](https://github.com/Pixelsprout/lararoc/tree/main/examples/notes-app), for example, has no `config/`, `console/`, `events/`, or `listeners/` directory.
- Run every command from the application root, because the [host](installation.md#meet-lararoc) reads `.env`, `resources/`, and `public/` from the working directory.
- Add the built executable, `/app`, to `.gitignore`, along with the usual entries such as `/node_modules`, `/public/build`, and `.env`.

<a name="file-naming-rules"></a>
### File Naming Rules

Name each file in PascalCase after what it holds, such as `routes/Web.roc`, `http/handlers/Notes.roc`, and `models/User.roc`. Each file defines a nominal type with the same name, and Roc type names start with a capital letter. A file that holds only values uses an empty tag union for the type:

```roc
Web := [].{
	routes : List(Route)
	routes = [
		Route.get("/", Welcome.show!),
	]
}
```

[`make:migration`](migrations.md#generating-migrations) names a migration file `M`, a timestamp, and a description, such as `M2026_12_06_000000_create_notes_table.roc`. The prefix makes migrations easy to find, since typing `M20` into your editor's file search lists them all.

If two files in different directories have the same name, import one of them with `as`. For example, `tests/Welcome.roc` and `http/handlers/Welcome.roc`:

```roc
import ../http/handlers/Welcome as WelcomeHandler
```

<a name="the-bootstrap-file"></a>
## The Bootstrap File

`main.roc` exports one value, `application`, of the type `Application`. This value is the whole application. The host reads it before it runs any command:

```roc
app [application] { pf: platform "https://github.com/Pixelsprout/lararoc/releases/download/..." }

import pf.Application
import pf.Auth
import pf.Middleware
import database/migrations/Migrations
import database/seeders/DatabaseSeeder
import http/middleware/HandleInertiaRequests
import models/User
import routes/Web
import tests/Tests

application : Application
application = Application.{
	routing: Application.Routing.{
		web: Web.routes,
	},
	middleware: Application.Groups.{
		web: [Middleware.append(HandleInertiaRequests.middleware)],
	},
	auth: Auth.session(User.auth),
	migrations: Migrations.all,
	seeder: DatabaseSeeder.run!,
	tests: Tests.all,
}
```

`Application` is a nominal record, and each of its fields has a default value. Write it as one literal with the type name, `Application.{ ... }`, so the fields you leave out take their default values.

Building the `Application` value runs no effect. A value that depends on `.env`, such as a config section, is a pure function of the Env that the host runs later.

<a name="application-fields"></a>
### Application Fields

| Field | Type | Default | Documentation |
| --- | --- | --- | --- |
| `routing.web` | `List(Route)` | `[]` | [Routing](routing.md) |
| `routing.api` | `List(Route)` | `[]`, with the prefix `/api` | [Routing](routing.md) |
| `routing.channels` | `List(Channel)` | `[]` | [Broadcasting](broadcasting.md) |
| `routing.health` | `Str` | `""`, no health route | [Routing](routing.md) |
| `middleware.global`, `.web`, `.api` | `List(Middleware.Operation)` | `[]` | [Middleware](middleware.md) |
| `config.cors` | `Config.Env -> Config.Cors` | the framework default | [Configuration](configuration.md#cors) |
| `config.database` | `Config.Env -> Config.Database` | the framework default | [Configuration](configuration.md#database) |
| `auth` | `Auth.Guard` | `Auth.none` | [Authentication](authentication.md) |
| `migrations` | `List(Migration)` | `[]` | [Migrations](migrations.md) |
| `seeder` | `{} => Try({}, Laravel.Error)` | does nothing | [Seeding](seeding.md) |
| `commands` | `List(Command)` | `[]` | [Console Commands](console.md) |
| `schedule` | `List(Schedule)` | `[]` | [Task Scheduling](scheduling.md) |
| `events` | `List(Event)` | `[]` | [Events](events.md) |
| `tests` | `List(Test)` | `[]` | [HTTP Tests](http-tests.md) |

`Application` has no field for models, because you don't register them. Each model states its own table, so any file that imports it can query it.

<a name="the-application-check"></a>
## The Application Check

The platform checks the `application` value when you run `roc check main.roc`. You write nothing for this check. If it finds a problem, `roc check` fails with `compile time crash`, and the message lists every problem:

```
The Application has 2 problems.
- the command "make thing" has a space in its name
- web: GET /users and api: GET /api/users both have the name "users.index"
```

Roc will still build and run an application that fails the check, but it stops with the same message as soon as you run a command, such as `serve` or `migrate`, so it never serves a request.

The check reports these problems:

| Item | Problem |
| --- | --- |
| Route | A name is empty. Two routes have the same name, in the same group or in `web` and `api`. A fallback route has a name. The application has more than 1,024 routes. A route has `Authenticate` or `RedirectIfAuthenticated` but no session, because it is an `api` route or it excludes `StartSession`. A route has `AuthenticateToken` but the application has no token guard. A route named `login`, `dashboard`, or `home` is not a `GET` or `ANY` route. |
| Command | A name is empty, has a space, or occurs twice. The application has more than 256 commands. |
| Migration | A name is empty or occurs twice. The application has more than 1,024 migrations. |
| Event | The event of a listener has an empty name. |
| Channel | A name is empty or occurs twice. |
| Test | A name is empty or occurs twice. |

> [!NOTE]
> The limits on routes, commands, and migrations come from the [host](installation.md#meet-lararoc). Laravel Rust tells each route, command, and migration apart by its Rust type, and the host can't create new types once it is built. So it ships with a fixed number of each: 1,024 routes, 256 commands, and 1,024 migrations. A higher limit needs a new platform release.

<a name="start-checks"></a>
### Checks When a Command Runs

The host makes more checks each time you run a command, because they need Laravel Rust or the Env:

- A command has the name of a framework command, such as `serve` or `test`.
- A schedule item names a command that does not exist.
- A framework config section needs a variable that `.env` does not set.
- A route URI has a syntax error.
- Two routes have the same method and URI.
- A route has the path of the [health route](routing.md#health-route).
- The model of the session guard has no `id`, `email`, `password`, or `remember_token` column.

A wrong route name in `Url.route!` or `Redirect.route` is not a check. It fails when the handler runs.
