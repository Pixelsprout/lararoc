## Hosted effects. An app imports the subsystem modules, not this one.
HostUrl := [].{

	## The URL of a named route. `params` is a JSON object. Err is a failure handle.
	route! : Str, Str => Try(Str, U64)

	to! : Str => Str
}
