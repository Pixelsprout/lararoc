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

A command is a named task that you run from the command line, such as `inspire`. Laravel provides the framework commands, such as `serve`, `migrate`, and `route:list`. You write app commands in Roc, and the [host](installation.md#meet-lararoc) adds each one to the framework's command list. An app command then works like a framework command: `list` shows it, `help` describes it, and the [schedule](scheduling.md) can run it.

<a name="running-commands"></a>
## Running Commands

Run every command through `roc main.roc`, from the app root. Give the command name as the first argument:

```shell
roc main.roc inspire
roc main.roc list
roc main.roc help inspire
```

`list` shows the framework commands and the app commands, with the description of each one. `help <name>` shows the description of one command.

A built executable accepts the same arguments:

```shell
roc build main.roc --output=app
./app inspire
```

<a name="writing-commands"></a>
## Writing Commands

<a name="defining-a-command"></a>
### Defining a Command

Put each command in a file in `console/`. A command is a `Command` value. `Command.new` accepts the name and the handle function, and `.description` sets the text that `list` and `help` show:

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

The handle function has the type `Command.Input => Try({}, Laravel.Error)`. It returns the same error type as a route handler, so `?` passes a framework failure up.

A second `.description` call replaces the first.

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

An application with several commands can keep the list in one module and register it with `commands: Commands.all`:

```roc
Commands := [].{
	all : List(Command)
	all = [
		Command.new("reports:send", send!).description("Send the daily reports"),
		Command.new("reports:prune", prune!),
	]
}
```

Each app command takes one slot of a fixed pool in the host. An application can have at most 256 commands.

<a name="command-names"></a>
### Command Names

The Application check rejects a command when:

- the name is empty,
- the name has a space,
- two commands have the same name,
- the application has more than 256 commands.

`roc check main.roc` reports each of these. A message about a space or a duplicate name says which command. A message about an empty name gives the command's position instead, such as `command 3 has an empty name`.

An app command must not use the name of a framework command, such as `serve`, `migrate`, `list`, or `route:list`. The name `test` is also taken, because the host runs the [feature tests](testing.md) with it. Only the host has the full list of framework names, so `roc check` can't catch this. Instead, the host refuses to run any command and names each command that breaks the rule:

```shell
The Application has 2 problems.
- the command "serve" has the name of a framework command
- the command "list" has the name of a framework command
```

Run `roc main.roc list` to see every name that is taken. Use a prefix with a colon, such as `reports:send`, to keep your names apart from the framework names.

<a name="exit-codes"></a>
### Exit Codes

The result of the handle function sets the exit code:

| Result | Output | Exit code |
| --- | --- | --- |
| `Ok({})` | None | 0 |
| `Err(Framework(failure))` | The framework message, on one line | 1 |
| `Err(Abort(n))` | `the command stopped with Abort(n)` | 1 |
| `Err(MissingEnv(name))` | `missing env NAME` | 1 |

An abort status is an HTTP status, not an exit code. `Err(Abort(3))` exits with code 1, not 3.

<a name="command-input"></a>
## Command Input

`Command.Input` is opaque, and it has no accessor yet. A command accepts no arguments and no options. Write `|_input|` for the parameter.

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

`Console.line!` writes plain text to standard output. `Console.error!` writes to standard error.

> [!WARNING]
> Call the `Console` functions only inside a command. A call from a route handler or a test body is a `crash`, and the host ends the process.

To write to the application log instead, use the `Log` module. The [logging documentation](logging.md) describes it.

<a name="inspiring-quotes"></a>
## Inspiring Quotes

`Inspiring.quote!` returns one of the framework's inspiring quotes at random, as `"The quote. - Its author"`. It has the type `() => Try(Str, Laravel.Error)`. The `inspire` command above shows it in use.
