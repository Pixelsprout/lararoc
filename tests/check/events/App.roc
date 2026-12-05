app [application] { pf: platform "../../../platform/main.roc" }

import pf.Application
import pf.Channel
import pf.Event
import pf.Laravel

Named := { id : U64 }.{
	name = || "named"
	encoder_for : _
	parser_for : _
}

Nameless := { id : U64 }.{
	name = || ""
	encoder_for : _
	parser_for : _
}

on_named! : Named => Try({}, Laravel.Error)
on_named! = |_event| Ok({})

on_nameless! : Nameless => Try({}, Laravel.Error)
on_nameless! = |_event| Ok({})

application : Application
application = Application.{
	routing: Application.Routing.{
		channels: [
			Channel.private("orders", |_request| Ok(Bool.True)),
			Channel.private("", |_request| Ok(Bool.True)),
			Channel.private("orders", |_request| Ok(Bool.False)),
		],
	},
	events: [Event.listen(on_named!), Event.listen(on_nameless!)],
}
