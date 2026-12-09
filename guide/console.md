# Console Commands

- [Introduction](#introduction)
- [Running Commands](#running-commands)
- [Writing Commands](#writing-commands)
    - [Defining a Command](#defining-a-command)
    - [Registering Commands](#registering-commands)
    - [Command Names](#command-names)
    - [Exit Codes](#exit-codes)
- [Command Input](#command-input)
- [Writing Output](#writing-output)
- [Inspiring Quotes](#inspiring-quotes)

<a name="introduction"></a>
## Introduction

A command is a named task that you run from the command line, such as `inspire`. The framework provides commands such as `serve`, `migrate`, and `route:list`, and you write your own app commands in Roc. The [host](installation.md#meet-lararoc) adds each app command to the framework's command list, so it works like a framework command: `list` shows it, `help` describes it, and the [schedule](scheduling.md) can run it.

<a name="running-commands"></a>
## Running Commands

Run every command through `roc main.roc` from the app root, with the command name as the first argument:

```shell
roc main.roc inspire
roc main.roc list
roc main.roc help inspire
```

`list` shows every framework command and app command with its description, and `help <name>` shows the description of one command.

A built executable accepts the same arguments:

```shell
roc build main.roc --output=app
./app inspire
```

<a name="writing-commands"></a>
## Writing Commands

<a name="defining-a-command"></a>
### Defining a Command

Put each command in a file in `console/`. A command is a `Command` value: `Command.new` accepts the name and the handle function, and `.description` sets the text that `list` and `help` show:

```roc
import pf.Command
import pf.Console
import pf.Inspiring
import pf.Laravel

Inspire := [].{
	command : Command
	command = Command.new("inspire", handle!).description("Display an inspiring quote")

	handle! : Command.Input => Try({}, Laravel.Error)
	handle! = |_input| {
		quote = Inspiring.quote!()?
		Console.line!(quote)
		Ok({})
	}
}
```

The handle function has the type `Command.Input => Try({}, Laravel.Error)`. It returns the same error type as a route handler, so `?` passes a failure up, and the command ends with the matching [exit code](#exit-codes).

<a name="registering-commands"></a>
### Registering Commands

List each command in the `commands` field of the Application in `main.roc`:

```roc
import console/Inspire

application : Application
application = Application.{
	# ...
	commands: [Inspire.command],
}
```

If you have several commands, you can keep the list in one module and register it with `commands: Commands.all`:

```roc
Commands := [].{
	all : List(Command)
	all = [
		Command.new("reports:send", send!).description("Send the daily reports"),
		Command.new("reports:prune", prune!),
	]
}
```

An application can have at most 256 commands, because the host has a fixed pool of 256 command slots, and only a change to the platform can make it bigger.

<a name="command-names"></a>
### Command Names

The [application check](structure.md#the-application-check) rejects a command when:

- the name is empty,
- the name has a space,
- two commands have the same name,
- the application has more than 256 commands.

`roc check main.roc` reports each of these. For a space or a duplicate name, the message says which command has the mistake. For an empty name, it gives the command's position instead, such as `command 3 has an empty name`.

Framework commands already use names such as `serve`, `migrate`, `list`, and `route:list`, so give each app command a name that is still free. The name `test` is taken too, because the host runs the [feature tests](testing.md) with it. `roc check` can't catch a taken name, because only the host has the full list of framework names. Instead, the host refuses to run any command, and its message lists each app command with a taken name:

```shell
The Application has 2 problems.
- the command "serve" has the name of a framework command
- the command "list" has the name of a framework command
```

To see every name that is taken, run `roc main.roc list`. A prefix with a colon, such as `reports:send`, keeps your names apart from the framework names.

<a name="exit-codes"></a>
### Exit Codes

The result of the handle function sets the exit code:

| Result | Output | Exit code |
| --- | --- | --- |
| `Ok({})` | None | 0 |
| `Err(Framework(failure))` | The framework message, on one line | 1 |
| `Err(Abort(n))` | `the command stopped with Abort(n)` | 1 |
| `Err(MissingEnv(name))` | `missing env NAME` | 1 |

An `Abort` status is an HTTP status, not an exit code, so `Err(Abort(3))` still exits with code 1.

<a name="command-input"></a>
## Command Input

Command arguments and options aren't supported yet. `Command.Input` is opaque and has no accessors, so write `|_input|` for the parameter.

<a name="writing-output"></a>
## Writing Output

The `Console` module writes to the terminal in the framework's console styles. Each function accepts a `Str` and returns `{}`:

```roc
write! : Command.Input => Try({}, Laravel.Error)
write! = |_input| {
	Console.line!("a line")
	Console.info!("an info")
	Console.warn!("a warning")
	Console.error!("an error")
	Ok({})
}
```

`Console.line!` writes plain text to standard output, and `Console.error!` writes to standard error.

> [!WARNING]
> Call the `Console` functions only inside a command. If a route handler or a test body calls one, the call crashes, and the host ends the process.

To write to the application log instead, use the `Log` module, which the [logging documentation](logging.md) describes.

<a name="inspiring-quotes"></a>
## Inspiring Quotes

`Inspiring.quote!` has the type `() => Try(Str, Laravel.Error)`, and it returns one of the framework's inspiring quotes at random, as `"The quote. - Its author"`. The [`inspire` command](#defining-a-command) above uses it.
