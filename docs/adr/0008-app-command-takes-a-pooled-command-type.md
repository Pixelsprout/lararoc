# An app command takes a pooled command type, and the host checks its name

`laravel-rust` registers one Rust type per console command (`Commands::add::<C>()`), and no instance data reaches the type. An app declares a command as a pure value, `Command.new("inspire", handle!).description("Display an inspiring quote")`, and lists it in the `commands` field of the Application. In the host, each app command takes one slot from a fixed pool of const generic command types (`RocCommand<N>`) with hand-written `clap` impls that read the name and the description from a table that the host fills before `configure()`. We chose this because the app command is then a real framework command: `./app inspire`, `list`, `help`, and `schedule.command("inspire")` all work by the framework's own rules. A check against `laravel-rust` 0.1.6 compiled and ran with no hidden API.

## Considered options

- **One dispatcher command**, `./app roc inspire`. Rejected: an app command is not top-level, and `list` does not show it.
- **The host reads argv before `Application::run()`** and runs an app command itself. Rejected: it bypasses the framework's shutdown, logging setup, and `schedule.command`.

## Consequences

- An app has a maximum number of commands, fixed when the platform is built. The first value is 256. The Application check reports an app that has more. A slot costs about 3 KB in the release binary.
- The framework does not check a pooled name. It accepts a name with a space, lets the last of two equal names win, and lets an app command silently replace `serve`, `migrate`, or `list`. The Application check therefore reports, and names the command, when a name is empty, has a space, or occurs twice. The host stops at start when a name equals a framework command name, because only the host knows those names.
- The framework does check the schedule: a schedule item that names an unknown command stops the start. The host adds no check.
- `schedule:run` starts the same executable for each due command. The child reads the same Application, so the slots match.
- The body is `handle! : Command.Input => Try({}, Error)`, with the same `Error` as a handler. `Ok({})` exits with code 0. An `Err` prints one line and exits with code 1.
- `Command.Input` is opaque and has no accessor. The pooled `clap` definition can pass free-form trailing arguments, so arguments and options can come later with no change to the body type.
