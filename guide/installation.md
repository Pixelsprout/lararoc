# Installation

- [Meet lararoc](#meet-lararoc)
    - [Why lararoc?](#why-lararoc)
- [Creating an Application](#creating-an-application)
    - [Installing Roc and Node](#installing-roc-and-node)
    - [Creating the Application](#creating-the-application)
    - [Serving the Application](#serving-the-application)
- [Initial Configuration](#initial-configuration)
- [Commands](#commands)
- [Next Steps](#next-steps)

<a name="meet-lararoc"></a>
## Meet lararoc

lararoc is a [Roc](https://www.roc-lang.org) platform for writing web applications the way you would write a Laravel application. You write the routes, handlers, models, policies, and tests in Roc, and [Laravel Rust](https://github.com/laravel/rust-framework) runs the HTTP server, the database, the session, and the framework commands underneath.

Your application is a Roc app, and the platform ships as a prebuilt Rust host, so you need neither Rust nor PHP to write one.

> [!WARNING]
> lararoc is experimental. Many Laravel features are missing, and a new release can break the API.

<a name="why-lararoc"></a>
### Why lararoc?

If you know Laravel, you already know the names. Routes are `Route.get` and `Route.post`, a migration is `Schema.create`, and the commands are `migrate`, `db:seed`, and `route:list`. Roc then type-checks all of it, so a wrong field name in a create record, an empty route name, or two routes with the same name fail `roc check` before the application runs.

The application itself is plain data: `main.roc` holds one `Application` record that lists the routes, the middleware, the migrations, the seeder, and the tests. Nothing is discovered at run time.

<a name="creating-an-application"></a>
## Creating an Application

<a name="installing-roc-and-node"></a>
### Installing Roc and Node

Each lararoc release pins one Roc version, and this release uses Roc 0.1.0. Follow the [Roc install guide](https://www.roc-lang.org/install) for your operating system, then check the version:

```shell
roc version
```

The platform runs on macOS on Apple silicon, Linux x64, and Linux arm64.

The starter application renders its pages with [Inertia](inertia.md) and React, so you also need [Node](https://nodejs.org) and npm.

<a name="creating-the-application"></a>
### Creating the Application

Each [release](https://github.com/Pixelsprout/lararoc/releases) publishes the lararoc installer as a Roc bundle, the `installer-<hash>.tar.zst` asset. Install the latest one under the name `lararoc`:

```shell
roc install lararoc https://github.com/Pixelsprout/lararoc/releases/download/<version>/installer-<hash>.tar.zst
```

`roc install` downloads the bundle, checks it against the hash in the URL, and builds the installer once. The result belongs to the Roc version that built it, so if you change Roc versions, install the installer again.

Next, create the application:

```shell
roc run lararoc new my-app
```

The `new` command writes the starter application, a copy of the [example app](https://github.com/Pixelsprout/lararoc/tree/main/examples/example-app), into a new `my-app` directory. The directory must not already exist. Then, inside `my-app`, the command:

1. Copies `.env.example` to `.env`.
2. Generates the application key with `roc main.roc key:generate`.
3. Runs the migrations and the seeder with `roc main.roc migrate --seed`.
4. Installs the npm packages with `npm install`.

The seeder adds the user `test@example.com` with the password `password`.

If a step fails, `new` stops and lists the commands it did not finish. Fix the problem, then run those commands in the application directory. The one exception is npm: if it is not installed, `new` skips `npm install`, so install Node and run `npm install` yourself.

The first line of `main.roc` names the platform bundle from the same release. Roc downloads and caches it the first time you run a command:

```roc
app [application] { pf: platform "https://github.com/Pixelsprout/lararoc/releases/download/..." }
```

Each installer creates applications for its own release, so to start an application on a newer release, install that release's installer.

<a name="serving-the-application"></a>
### Serving the Application

Start the HTTP server and the Vite development server:

```shell
npm run dev
```

`npm run dev` restarts the HTTP server when a `.roc` file or `.env` changes. To run the two servers in separate terminals, use `roc main.roc serve` and `npm run dev:vite`.

Open `http://localhost:8000` in your browser.

<a name="initial-configuration"></a>
## Initial Configuration

The host reads `.env` from the directory you run a command in, so run every command from the application root.

The starter's `.env.example` uses SQLite. To use PostgreSQL or MySQL, set `DB_CONNECTION` and `DATABASE_URL` in `.env`. The environment and the config sections are covered in the [configuration documentation](configuration.md).

<a name="commands"></a>
## Commands

The application is the only entry point. Every framework command, and every command you write, runs through `roc main.roc`:

| Job | Command |
| --- | --- |
| Serve the application | `roc main.roc serve` |
| Run a framework command | `roc main.roc migrate`, `roc main.roc route:list`, `roc main.roc db:seed` |
| Run one of your own commands | `roc main.roc inspire` |
| Check the types and the `Application` record | `roc check main.roc` |
| Run the pure tests | `roc test main.roc` |
| Run the feature tests | `roc main.roc test` |
| Format the code | `roc fmt` |
| Build an executable | `roc build main.roc --output=app`, then `./app serve` |

> [!NOTE]
> Write `roc main.roc route:list`, not `roc main.roc -- route:list`. The `--` form does not work.

Treat `roc check main.roc` as the gate. `roc build` still writes an executable when the application has errors, but that executable stops at startup with the same message `roc check` gives.

<a name="next-steps"></a>
## Next Steps

Next, read the [directory structure](structure.md) to learn where each file goes, then [routing](routing.md) to add a page. For a complete small application, see the [notes app](https://github.com/Pixelsprout/lararoc/tree/main/examples/notes-app). It has login, a model, validation, a policy, Inertia pages, and feature tests.
