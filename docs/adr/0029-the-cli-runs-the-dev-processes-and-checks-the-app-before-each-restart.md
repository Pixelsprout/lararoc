# The CLI runs the dev processes, and it checks the app before each restart

A developer wants one command that serves the app and its frontend, as `laravel dev` does for `laravel-rust`. `roc run lararoc dev` finds the app root, starts Vite with `npm run dev:vite`, and starts `roc main.roc serve`. Roc reloads the app's code in the running server when a `.roc` file changes. If the new code has a type error, Roc prints the errors and keeps the old code. The host reads `.env` only when it starts, so the CLI reads the modified time of each `.roc` file and of `.env` every 300 ms. If `.env` changes, the CLI runs `roc check main.roc`. If the check passes, it stops the server and starts it again. If the check fails, it prints the errors and keeps the old server. If the server is not running, because the app did not compile when `dev` started or because the server stopped, a change to any watched file starts it after the check passes. `roc run lararoc <command>` runs `roc main.roc <command>` in the app root, so a developer can run a command from any directory of the app. We chose the CLI because the process that watches the app must stay up while the app does not compile: `roc main.roc serve` exits if the app does not compile when it starts. We chose a check before each restart because a type error must not stop the server.

## Considered options

- **A framework command, `roc main.roc dev`.** Rejected: the host is the app, so `dev` cannot start when the app does not compile, and the host must then compile and start itself.
- **Keep `npm run dev`, with `concurrently` and `nodemon`.** Rejected: nodemon restarts on each save, so it replaces Roc's reload with a full restart, and a type error stops the server. The app also needs two npm packages only to run processes.
- **Restart the server on each `.roc` change.** Rejected: Roc reloads the code in place, so a restart only adds time.
- **Build an executable into `storage/` and run it.** Rejected for now: `roc build` writes an executable when the app has errors, so the CLI still needs the check, and an executable has no reload.
- **An OS file watcher.** Rejected: basic-cli has none, and to poll a few hundred files costs little.

## Consequences

- `dev` is a name that the CLI keeps. `roc run lararoc -- dev` runs an app command named `dev`, as the Laravel CLI does.
- The CLI watches `.roc` files in the app root and below it, but not in `node_modules`, `storage`, `public`, or a directory whose name starts with a dot. Vite watches the frontend files itself.
- If the check fails after `.env` changes, the server keeps the old `.env`. The CLI restarts the server after the next change that passes the check.
- On Ctrl-C, the CLI stops each child process and its descendants.
- If npm is not installed, `dev` starts only the server and prints a warning. ADR 0030 replaces this: `dev` starts the processes in `Procfile.dev`, and `sh` reports a missing npm.
- The starter drops the `dev` and `dev:server` scripts, `concurrently`, and `nodemon`. `dev:vite` stays, because the CLI starts Vite through it.
- `dev` and the forwarded commands read no release data, so a CLI from an older release serves an app on a newer one. The Roc version still ties the CLI to the compiler that built it.
- lararoc has no queue. When it gets one, `dev` starts a worker beside the server.
- A developer types `roc run lararoc dev`. The installation guide shows a shell alias that shortens it to `lararoc dev`.
