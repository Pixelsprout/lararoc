# Installation

- [Meet lararoc](#meet-lararoc)
    - [Why lararoc?](#why-lararoc)
- [Creating an Application](#creating-an-application)
    - [Installing Roc and Node](#installing-roc-and-node)
    - [Creating the Application](#creating-the-application)
    - [Updating the Installer](#updating-the-installer)
    - [Serving the Application](#serving-the-application)
    - [Dev Processes](#dev-processes)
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

The default starter uses Inertia and React. If you want Roc in the browser too, follow the [Roc Signals setup](roc-signals.md) to build the frontend with Roc alone.

Each lararoc release pins a Roc version, and this release uses Roc 0.1.0. Follow the [Roc install guide](https://www.roc-lang.org/install) for your operating system, then check the version:

```shell
roc version
```

The platform runs on macOS on Apple silicon, Linux x64, and Linux arm64.

The Inertia starter renders its pages with [Inertia](inertia.md) and React, so you also need [Node](https://nodejs.org) and npm.

<a name="creating-the-application"></a>
### Creating the Application

Each [release](https://github.com/Pixelsprout/lararoc/releases) publishes the lararoc installer as a Roc bundle, the `installer-<hash>.tar.zst` asset. Install the latest one under the name `lararoc`:

```shell
roc install lararoc https://github.com/Pixelsprout/lararoc/releases/download/0.4.1/installer-GeKcFKPomFN6tDXr9xWV1o7tLfsagfFe1dTzXkPpH4aw.tar.zst
```

`roc install` checks the download against the hash in the URL, then compiles the installer so later runs don't rebuild it. The compiled installer only works with the Roc version that built it, so reinstall it after you upgrade Roc.

To choose a starter kit, run the installer without a directory.

```shell
roc run lararoc new
```

Choose **Inertia + React** or **Roc Signals**, enter a new directory such as `my-app` and confirm both choices. Press Enter at the confirmation prompt to cancel. The directory must not already exist.

For scripts, specify the kit and directory in one command.

```shell
roc run lararoc new my-app --kit=roc-signals
```

Use `--kit=inertia-react` for Inertia + React, or omit the option to get the same starter. Both `--kit=roc-signals` and `--kit roc-signals` work.

The installer copies `.env.example` to `.env`, generates the application key and runs the migrations and seeder. It then runs `npm install` for Inertia or builds the [Roc Signals](roc-signals.md) welcome page as WebAssembly.

The seeder adds the user `test@example.com` with the password `password`.

If a step fails, `new` stops and lists the commands it did not finish, so you can fix the problem and then run those commands yourself in the application directory. npm is the exception: if it isn't installed, `new` skips `npm install` instead of stopping, so install Node and run `npm install` afterwards.

The first line of `main.roc` points to the platform bundle from the same release, which Roc downloads and caches the first time you run a command:

```roc
app [application] { pf: platform "https://github.com/Pixelsprout/lararoc/releases/download/..." }
```

<a name="updating-the-installer"></a>
### Updating the Installer

Run `roc run lararoc version` from any directory to see which CLI release you have.

Run `roc run lararoc update` from any directory to point `lararoc` at the latest stable release. If you use the shell alias below, run `lararoc update`. The installer checks that the new CLI starts before switching and prints the backup path. Existing applications keep the platform URL in `main.roc`.

Installers through 0.3.0 don't have the `update` command. Once a release includes it, you can switch from an older installer by running `roc run <installer-url> update` with the new bundle URL. To keep two versions side by side, install the second under a different name.

<a name="serving-the-application"></a>
### Serving the Application

Start the HTTP server and the frontend process from the directory you created.

```shell
cd my-app
roc run lararoc dev
```

Then open `http://localhost:8000` in your browser. `dev` puts the name of each process, such as `server` or `vite`, before each line of its output, so you can tell them apart in one terminal, and one Ctrl-C stops them all.

When you save a `.roc` file, the server reloads the new code without a restart. If the code has a type error, the server prints the errors and keeps running the old code, so a half-finished edit never takes the application down. The server reads `.env` only when it starts, so `dev` restarts it when `.env` changes, but only after `roc check main.roc` passes.

To type `lararoc dev` instead, add an alias to your shell's startup file, such as `~/.zshrc`:

```shell
alias lararoc="roc run lararoc"
```

<a name="dev-processes"></a>
### Dev Processes

`dev` always starts the HTTP server itself, and starts every other process listed in `Procfile.dev` in the application root. Each line is `name: command`, the same format Foreman and Overmind read. The Signals starter runs `roc run lararoc signals:watch`. The Inertia starter starts Vite with this line:

```
vite: npm run dev:vite
```

To run another process next to the server, such as a worker that runs one of your own commands, add a line for it:

```
vite: npm run dev:vite
worker: roc main.roc reports:watch
```

The file follows these rules:

- `dev` runs each command with `sh -c` in the application root, so a command can use pipes and `&&`.
- A name can have letters, digits, `-` and `_`, so the labels line up in the output.
- `server` is reserved, because `dev` starts the server itself.
- `dev` skips blank lines and lines that start with `#`, so you can comment out a process.

> [!NOTE]
> The server isn't a line in the file, because `dev` checks the application before it starts the server and restarts it when `.env` changes. A line that you could rename or delete would leave `dev` unable to find it.

If a line is wrong, such as a line without `:` or two lines with the same name, `dev` prints the line number and the problem, and starts nothing. Without a `Procfile.dev`, `dev` starts only the server.

`dev` reads `Procfile.dev` only when it starts, so after you change the file, stop `dev` and start it again. Unlike the server, a process from the file doesn't restart: if it stops, `dev` prints its name and exit code and keeps the other processes running. That's also what happens if npm isn't installed: `sh` prints the error after the `vite` label, and `dev` reports exit code 127.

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
| Build the server and frontend | `roc run lararoc build` |
| Build an executable | `roc build main.roc --output=app`, then `./app serve` |

The `build` command checks the server and compiles it to `app`. With `vite.config.ts`, it runs `npm run build`. With `vendor/roc-signals/`, it [builds and packages the Signals app](roc-signals.md#test-and-build).

`roc run lararoc` runs any `roc main.roc` command from a subdirectory too. It finds the nearest server `main.roc` above you and runs the command there, so `roc run lararoc route:list` works from `http/handlers/`. `roc run lararoc dev`, `new`, `version`, `update`, `build`, `signals:build`, `signals:watch` and `help` run the installer's own commands, so to run one of your own commands with one of those names, put `--` before it: `roc run lararoc -- dev`. `roc main.roc` is different: write `roc main.roc route:list`, because `roc main.roc -- route:list` does not work.

Treat `roc check main.roc` as the gate. `roc build` still writes an executable when the application has errors, but that executable stops with the same message `roc check` gives as soon as you run a command.

<a name="next-steps"></a>
## Next Steps

Next, read the [directory structure](structure.md) to learn where each file goes, then [routing](routing.md) to add a page. For a complete small application, see the [notes app](https://github.com/Pixelsprout/lararoc/tree/main/examples/notes-app). It has login, a model, validation, a policy, Inertia pages, and feature tests.
