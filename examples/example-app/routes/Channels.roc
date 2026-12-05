import pf.Channel

Channels := [].{
	routes : List(Channel)
	routes = [
		Channel.private("example-channel", |_request| Ok(Bool.True)),
	]
}
