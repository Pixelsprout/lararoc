---
status: proposed
---

# The app lists its dev processes in Procfile.dev

`roc run lararoc dev` starts the server and Vite, and the Vite command is fixed in the CLI. An app that does not use Vite, such as an app with roc-signals or with server-side templates, cannot change it. An app also cannot add a process, such as a queue worker. So the app lists its dev processes in `Procfile.dev` in the app root. Each line is `name: command`. `dev` reads the file when it starts, runs each command with `sh -c` in the app root, and puts the name before each line of the output of that process. The server is not in the file: `dev` always starts `roc main.roc serve` itself, because the check before each start and the restart on a change to `.env` apply only to the server. If the app has no `Procfile.dev`, `dev` starts only the server. We chose a Procfile because Foreman, Overmind, and Rails use the same format, and the CLI can read it while the app does not compile.

## Considered options

- **A `dev` key in `package.json`.** Rejected: it ties the dev processes to npm, and an app without a JavaScript frontend has no `package.json`.
- **A field in the `Application` record.** Rejected: the CLI must read the processes while the app does not compile, as ADR 0029 records.
- **A JSON or TOML file.** Rejected: basic-cli has no parser for these formats, and a process needs only a name and a command.
- **The server as a line in the file.** Rejected: `dev` checks the app before it starts the server, and restarts the server when `.env` changes. A developer could remove or rename the line, and then `dev` cannot find the server.

## Consequences

- The starter ships a `Procfile.dev` with the line `vite: npm run dev:vite`.
- The name `server` is reserved. If a line uses it, `dev` stops before it starts a process.
- If a line is not `name: command`, `dev` prints the line number and stops before it starts a process. `dev` skips empty lines and lines that start with `#`.
- `dev` pads each name to the length of the longest name, so the output stays in columns.
- `dev` reads `Procfile.dev` only when it starts. After a change to the file, the developer stops `dev` and starts it again.
- A process from `Procfile.dev` does not restart. If it stops, `dev` prints its exit code and keeps the other processes running.
- This replaces the npm check of ADR 0029. If npm is not installed, `sh` prints the error with the `vite` label, and `dev` reports exit code 127.
- An app with server-side templates needs no line. If the app embeds a template with `import "…" as x : Str`, Roc reloads the server when the template changes.
- An app with roc-signals adds a line for the command that builds its frontend.
- When lararoc gets a queue, the starter adds a `worker` line.
