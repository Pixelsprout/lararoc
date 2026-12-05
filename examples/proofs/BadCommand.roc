app [application] { pf: platform "../../platform/main.roc" }

import pf.Application
import pf.Command

## An app command with the name of a framework command. The host must stop at start.
application : Application
application = Application.{
	commands: [Command.new("serve", |_input| Ok({})), Command.new("list", |_input| Ok({}))],
}
