# App as data

`laravel-rust` builds an application through an effectful builder that the app's `main` drives. A Roc app instead exports one pure `Application` value from `main.roc`, written as one record literal with defaulted fields, and the host is the only driver: it reads the value once at start, builds the Laravel application from it, and owns the process. We chose this because `Application::run()` must own argv and the tokio runtime, because a pure value can be tested with `expect`, and because Roc has no ambient state for a registration effect to write to.

## Considered options

- **Builder effects.** A `main!` that calls hosted effects such as `Route.get!` in order, to mirror the Rust builder call for call. Rejected: registration order becomes a source of errors, the route table is not testable without a host, and the fidelity rules already exclude a threaded builder.
- **Pure `with_*` chain.** `Application.configure().with_routing(...)` as a pure fluent builder, the shape of PHP and Rust Laravel. Rejected: a record with defaulted fields is the plainer Roc form, gives the same defaults, and lets `expect` read the fields. The field names keep the Laravel nouns (`routing`, `middleware`, `auth`).
- **`basic-webserver` contract.** `program = { init!, respond! }` with an app-chosen `Context`. Rejected: the fidelity rules remove the context argument, and routing would become app code and not a Laravel route file.

## Consequences

- Boot runs no app code with effects. A value that depends on `.env` is a pure function of the Env that the host runs (see `0003-config-section-is-a-function-of-env.md`).
- Roc has no discovery, so commands, listeners, config, and seeders are explicit fields of the record.
- The host cannot add a route or listener after start.
- A platform constant runs the Application check on the value, so the compiler reports a broken rule with no call in `main.roc`. The same check stops the app at start.
