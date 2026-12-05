## Hosted effects. An app imports the subsystem modules, not this one.
HostLog := [].{

	## level: 0 debug, 1 info, 2 warn, 3 error. The fields are JSON object text.
	write! : U8, Str, Str => {}
}
