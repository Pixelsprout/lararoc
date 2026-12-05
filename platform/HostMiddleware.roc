## Hosted effects. An app imports the subsystem modules, not this one.
HostMiddleware := [].{

	## Runs the rest of the pipeline. The host keeps the response and returns its status.
	next! : {} => U16
}
