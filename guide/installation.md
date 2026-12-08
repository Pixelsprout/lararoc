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

lararoc is a [Roc](https://www.roc-lang.org) platform for writing web applications in the shape of a Laravel application. You write routes, handlers, models, policies, and tests in Roc. [Laravel Rust](https://github.com/laravel/rust-framework) runs the HTTP server, the database, the session, and the framework commands.

An application is a Roc app. The platform is a prebuilt Rust host, so you do not need Rust or PHP to write an application.

> [!WARNING]
> lararoc is experimental. Many Laravel features are missing, and a new release can break the API.

<a name="why-lararoc"></a>
### Why lararoc?

If you know Laravel, you already know the names. Routes are `Route.get` and `Route.post`, a migration is `Schema.create`, and the commands are `migrate`, `db:seed`, and `route:list`. Roc adds a type check on all of it. A wrong field name in a create record, an empty route name, or two routes with the same name fail `roc check` before the application runs.

The application is plain data. The `main.roc` file holds one `Application` record that lists the routes, the middleware, the migrations, the seeder, and the tests. Nothing is discovered at run time.

<a name="creating-an-application"></a>
## Creating an Application

<a name="installing-roc-and-node"></a>
### Installing Roc and Node

Each lararoc release pins one Roc version. This release uses Roc 0.1.0. Follow the [Roc install guide](https://www.roc-lang.org/install) for your operating system, then check the version:

```shell
roc version
```

The platform runs on macOS on Apple silicon, Linux x64, and Linux arm64.

The starter application renders its pages with [Inertia](inertia.md) and React, so you also need [Node](https://nodejs.org) and npm.

<a name="creating-the-application"></a>
### Creating the Application

Each [release](https://github.com/Pixelsprout/lararoc/releases) publishes the lararoc installer as a Roc bundle, the `installer-<hash>.tar.zst` asset. This command installs the installer of the latest release under the name `lararoc`:

```shell
roc install lararoc https://github.com/Pixelsprout/lararoc/releases/download/<version>/installer-<hash>.tar.zst
```

`roc install` downloads the bundle, checks it against the hash in the URL, and builds the installer one time. The installation belongs to the Roc version that made it. If you change your Roc version, install the installer again.

Next, create the application:

```shell
roc run lararoc new my-app
```

The `new` command writes the starter application into the `my-app` directory. The directory must not exist. The starter is a copy of the [example app](https://github.com/Pixelsprout/lararoc/tree/main/examples/example-app). Then the command does these steps in `my-app`:

1. It copies `.env.example` to `.env`.
2. It generates the application key with `roc main.roc key:generate`.
3. It runs the migrations and the seeder with `roc main.roc migrate --seed`.
4. It installs the npm packages with `npm install`.

The seeder adds the user `test@example.com` with the password `password`.

If a step fails, `new` stops and lists the commands that it did not finish. Fix the problem, then run those commands in the application directory. If npm is not installed, `new` skips `npm install`. Install Node, then run `npm install` yourself.

The first line of `main.roc` names the platform bundle of the same release. Roc downloads and caches the platform bundle the first time you run a command:

```roc
app [application] { pf: platform "https://github.com/Pixelsprout/lararoc/releases/download/..." }
```

Each installer creates applications for its own release. To create an application for a newer release, install the installer of that release.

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

The host reads the `.env` file from the directory in which you run a command. Run every command from the application root.

The `.env.example` file of the starter uses SQLite. To use PostgreSQL or MySQL, set `DB_CONNECTION` and `DATABASE_URL` in `.env`. The [configuration documentation](configuration.md) describes the environment and the config sections.

<a name="commands"></a>
## Commands

The application is the only entry point. You run each framework command and each command of your own through `roc main.roc`:

| Job | Command |
| --- | --- |
| Serve the application | `roc main.roc serve` |
| Run a framework command | `roc main.roc migrate`, `roc main.roc route:list`, `roc main.roc db:seed` |
| Run a command of the application | `roc main.roc inspire` |
| Check the types and the `Application` record | `roc check main.roc` |
| Run the pure tests | `roc test main.roc` |
| Run the feature tests | `roc main.roc test` |
| Format the code | `roc fmt` |
| Build an executable | `roc build main.roc --output=app`, then `./app serve` |

> [!NOTE]
> Write `roc main.roc route:list`, not `roc main.roc -- route:list`. The `--` form does not work.

`roc check main.roc` is the gate. `roc build` writes an executable for an application with errors, and that executable stops at start with the same message that `roc check` gives.

<a name="next-steps"></a>
## Next Steps

Read the [directory structure](structure.md) to learn where each file goes, then [routing](routing.md) to add a page. The [notes app](https://github.com/Pixelsprout/lararoc/tree/main/examples/notes-app) shows every part of a small application: log in, a model, validation, a policy, Inertia pages, and feature tests.
