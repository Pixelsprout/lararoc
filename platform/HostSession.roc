## Hosted effects. An app imports the subsystem modules, not this one.
HostSession := [].{

	## The value as JSON text. Empty when the key is missing or the request has no session.
	get! : Str => Str

	has! : Str => Bool

	## kind: 0 put, 1 flash, 2 forget. Returns an empty string or the failure message.
	write! : U8, Str, Str => Str
}
