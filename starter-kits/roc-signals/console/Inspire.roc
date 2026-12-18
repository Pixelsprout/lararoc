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
