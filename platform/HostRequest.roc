import Input

## Hosted effects. An app imports the subsystem modules, not this one.
HostRequest := [].{

	## Validates the input of the current request with the JSON rule set of `Rule.encode`.
	## Ok holds each field of the rule set that has a value in the input. Err is a failure handle.
	validate! : Str => Try(List(Input.Field), U64)
}
