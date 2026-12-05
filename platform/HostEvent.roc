## Hosted effects. An app imports the subsystem modules, not this one.
HostEvent := [].{

	## Runs every listener of the event name through the framework dispatcher.
	## kind: 0 ok, 4 abort (status), 5 failure (failure = the handle of a `Laravel.Failure`)
	dispatch! : Str, Str => { kind : U8, status : U16, failure : U64 }
}
