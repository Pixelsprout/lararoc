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

lararoc is a [Roc](https://www.roc-lang.org) platform for writing web applications the way you would write a Laravel application. You write the routes, handlers, models, policies, and tests in Roc. The platform's host runs them: it is a prebuilt Rust program on top of [Laravel Rust](https://github.com/laravel/rust-framework), which provides the HTTP server, the database, the session, and the framework commands.

> [!WARNING]
> lararoc is experimental. Many Laravel features are missing, and a new release can break the API.

<a name="why-lararoc"></a>
### Why lararoc?

lararoc uses the same API as Laravel, so routes are `Route.get` and `Route.post`, a migration is `Schema.create`, and the commands are `migrate`, `db:seed`, and `route:list`. The difference is that Roc type-checks all of it: a wrong field name in a create record, an empty route name, or two routes with the same name fail `roc check` before the application runs.

The application itself is plain data: `main.roc` holds one `Application` record that lists the routes, the middleware, the migrations, the seeder, and the tests. Unlike Laravel, which finds migrations and event listeners by scanning folders, lararoc runs only what that record lists, so `main.roc` shows you the whole application in one place.

<a name="creating-an-application"></a>
## Creating an Application

<a name="installing-roc-and-node"></a>
### Installing Roc and Node

Each lararoc release pins a Roc version, and this release uses Roc 0.1.0. Follow the [Roc install guide](https://www.roc-lang.org/install) for your operating system, then check the version:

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

`roc install` checks the download against the hash in the URL, then compiles the installer so later runs don't rebuild it. The compiled installer only works with the Roc version that built it, so reinstall it after you upgrade Roc.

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

If a step fails, `new` stops and lists the commands it did not finish, so you can fix the problem and then run those commands yourself in the application directory. npm is the exception: if it isn't installed, `new` skips `npm install` instead of stopping, so install Node and run `npm install` afterwards.

The first line of `main.roc` points to the platform bundle from the same release, which Roc downloads and caches the first time you run a command:

```roc
app [application] { pf: platform "https://github.com/Pixelsprout/lararoc/releases/download/..." }
```

The installer always starts applications on the release you installed it from. To start one on a newer release, run `roc install` again with the URL from that release.

<a name="serving-the-application"></a>
### Serving the Application

Start the HTTP server and the Vite development server from any directory of the application:

```shell
roc run lararoc dev
```

Then open `http://localhost:8000` in your browser. `dev` puts `server` or `vite` before each line of their output, so you can tell the two servers apart in one terminal, and one Ctrl-C stops both.

When you save a `.roc` file, the server reloads the new code without a restart. If the code has a type error, the server prints the errors and keeps running the old code, so a half-finished edit never takes the application down. The server reads `.env` only when it starts, so `dev` restarts it when `.env` changes, but only after `roc check main.roc` passes.

If npm isn't installed, `dev` starts only the HTTP server and prints a warning.

To type `lararoc dev` instead, add an alias to your shell's startup file, such as `~/.zshrc`:

```shell
alias lararoc="roc run lararoc"
```

<a name="initial-configuration"></a>
## Initial Configuration

The host reads `.env` from the directory you run a command in, so run every command from the application root, or through `roc run lararoc`, which runs it there for you.

The starter's `.env.example` uses SQLite. To use PostgreSQL or MySQL, set `DB_CONNECTION` and `DATABASE_URL` in `.env`. For how the host reads `.env` and how to define config sections, see the [configuration documentation](configuration.md).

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

`roc run lararoc` runs any `roc main.roc` command from a subdirectory too. It finds the nearest `main.roc` above you and runs the command there, so `roc run lararoc route:list` works from `http/handlers/`. `roc run lararoc dev`, `new`, and `help` run the installer's own commands, so to run one of your own commands with one of those names, put `--` before it: `roc run lararoc -- dev`. `roc main.roc` is different: write `roc main.roc route:list`, because `roc main.roc -- route:list` does not work.

Treat `roc check main.roc` as the gate. `roc build` still writes an executable when the application has errors, but that executable stops with the same message `roc check` gives as soon as you run a command.

<a name="next-steps"></a>
## Next Steps

Next, read the [directory structure](structure.md) to learn where each file goes, then [routing](routing.md) to add a page. For a complete small application, see the [notes app](https://github.com/Pixelsprout/lararoc/tree/main/examples/notes-app). It has login, a model, validation, a policy, Inertia pages, and feature tests.
