## Hosted effects. An app imports the subsystem modules, not this one.
HostEvent := [].{

	## Runs every listener of the event name through the framework dispatcher.
	dispatch! : Str, Str => Dispatched

	## `Failure` holds the handle of a `Laravel.Failure`.
	Dispatched := [Done, Abort(U16), Failure(U64)]
}
