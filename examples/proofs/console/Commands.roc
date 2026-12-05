import pf.Command
import pf.Console
import pf.Laravel
import ../models/MissingRow as MissingRow

Commands := [].{
	all : List(Command)
	all = [
		Command.new("proofs:abort", |_input| Err(Abort(1))),
		Command.new("proofs:framework-failure", framework_failure!),
		Command.new("proofs:write", write!).description("Write one line in each console style"),
	]
}

framework_failure! : Command.Input => Try({}, Laravel.Error)
framework_failure! = |_input| {
	_ = MissingRow.find!(1)?
	Ok({})
}

write! : Command.Input => Try({}, Laravel.Error)
write! = |_input| {
	Console.line!("a line")
	Console.info!("an info")
	Console.warn!("a warning")
	Console.error!("an error")
	Ok({})
}
