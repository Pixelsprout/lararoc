## Hosted effects. An app imports the subsystem modules, not this one.
HostMiddleware := [].{

	## Runs the rest of the pipeline. The host keeps the response and returns its status.
	next! : {} => U16

	## The headers of the response that `next!` keeps. Names are in lower case.
	headers! : {} => List({ name : Str, value : Str })
}
