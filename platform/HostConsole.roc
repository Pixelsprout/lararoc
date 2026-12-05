## Hosted effects. An app imports the subsystem modules, not this one.
HostConsole := [].{

	## level: 0 line, 1 info, 2 warn, 3 error. False outside a command.
	write! : U8, Str => Bool

	## An `Err` is the handle of a `Laravel.Failure`.
	quote! : {} => Try(Str, U64)
}
