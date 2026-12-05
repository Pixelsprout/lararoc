## Hosted effects. An app imports the subsystem modules, not this one.
HostConfig := [].{

	## The Env that the host read at start, after the framework removed blank values.
	env! : {} => List({ key : Str, value : Str })

	## The `app` section of the framework config of the current application.
	app! : {} => { name : Str, env : Str, debug : Bool, url : Str }
}
