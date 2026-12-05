## Hosted effects. An app imports the subsystem modules, not this one.
HostUrl := [].{

	## The URL of a named route. `params` is a JSON object. Err is the framework message.
	route! : Str, Str => Try(Str, Str)

	to! : Str => Str
}
