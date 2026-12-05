app [application] { pf: platform "../../../platform/main.roc" }

import pf.Application
import pf.Command
import pf.Laravel

run! : Command.Input => Try({}, Laravel.Error)
run! = |_input| Ok({})

application : Application
application = Application.{
	commands: [
		Command.new("inspire", run!),
		Command.new("make thing", run!),
		Command.new("", run!),
		Command.new("inspire", run!),
	],
}
