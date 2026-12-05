# A config section is a pure function of the Env

Laravel PHP writes a config file as an array with `env()` calls and reads it by string key (`config('services.sentry.dsn')`). A Roc app instead writes each section as a pure function `Config.Env -> <Section>`, and a handler reads an app-owned section with the function as the key: `Config.get!(Services.sentry)`. We chose this because it keeps the section's type through the read, it is the Rust port's shape (`fn database(env: &Env) -> Database`), `expect` can test a section with a made-up Env, and start still runs no app effect.

## Considered options

- **Data with env markers.** `{ dsn: Env.var("SENTRY_DSN") }`, resolved by the host into a tree and read with `Config.get!("services.sentry.dsn")`. Rejected: the read returns a string, and a wrong key is a runtime error.
- **Compile-time embed.** `import ".env" as env_text : Str`. Rejected: the binary contains the secrets, and a deploy cannot change them.

## Consequences

- The host keeps the Env after start. `Config.get!` copies it into Roc and runs the section again at each call.
- `Config.get!` is the only door to the Env. A handler cannot read one variable.
- The host does not know an app-owned section, so a missing required variable fails at the first read (`MissingEnv(Str)`, a 500), not at start. A framework section still fails at start.
- The `config` field of `Application` is a closed record of framework sections. An app-owned section has no entry.
- A framework section with Laravel logic (`Config.Database`) is an opaque list of steps that the host replays on the Rust type. An app cannot read its fields.
- The platform section types sit inside the `Config` module, because an app file `config/Cors.roc` already owns the module name `Cors`.
