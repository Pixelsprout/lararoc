import Laravel
import Problems
import Reply

## An app command. Each one takes a slot of the host's command pool.
Command := { name : Str, description : Str, handle : Input => Try({}, Laravel.Error) }.{

	## The command line of a run. The type stays opaque, so that arguments can come later without a change to it.
	Input :: [Input].{
		for_host : Input
		for_host = Input
	}

	limit : U64
	limit = 256

	new : Str, (Input => Try({}, Laravel.Error)) -> Command
	new = |name, handle!| { name, description: "", handle: handle! }

	## The text that `list` and `help` show. A second `.description(..)` replaces the first.
	description : Command, Str -> Command
	description = |command, text| { ..command, description: text }

	run_for_host! : List(Command), U64 => Reply
	run_for_host! = |commands, index| match commands.get(index) {
		Ok(command) => Reply.from_try((command.handle)(Input.for_host))
		Err(_) => Reply.no_item("command")
	}

	## The command rules of the Application check. A framework name is a start check of the host.
	problems : List(Command) -> List(Str)
	problems = |commands| {
		var $named = []
		var $found = []
		var $position = 0.U64
		for command in commands {
			$position = $position + 1
			label = "command ${$position.to_str()}"
			if command.name.is_empty() {
				$found = $found.append("${label} has an empty name")
			} else {
				if command.name.contains(" ") {
					$found = $found.append("the command \"${command.name}\" has a space in its name")
				}
				$named = $named.append({ label, name: command.name })
			}
		}
		$found
			.concat(Problems.repeated($named))
			.concat(Problems.too_many(commands.len(), limit, "commands"))
	}
}

pass! : Command.Input => Try({}, Laravel.Error)
pass! = |_input| Ok({})

expect Command.problems([Command.new("a", pass!), Command.new("b:c", pass!)]) == []
expect Command.problems([Command.new("a", pass!), Command.new("", pass!)]) == ["command 2 has an empty name"]
expect Command.problems([Command.new("make thing", pass!)]) == ["the command \"make thing\" has a space in its name"]
expect Command.problems([Command.new("a", pass!), Command.new("a", pass!)]) == ["command 1 and command 2 both have the name \"a\""]
expect Command.problems(List.repeat(Command.new("a", pass!), 257).map_with_index(|c, i| { ..c, name: "c${i.to_str()}" })) == ["the app has 257 commands; the limit is 256"]
expect Command.new("a", pass!).description("x").description("y").description == "y"
