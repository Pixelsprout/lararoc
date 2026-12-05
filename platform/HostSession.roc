## Hosted effects. An app imports the subsystem modules, not this one.
HostSession := [].{

	## The value as JSON text. Empty when the key is missing or the request has no session.
	get! : Str => Str

	has! : Str => Bool

	## Returns 0, or the handle of the framework error.
	write! : Str, Write => U64

	## A change to the value of one key. `Put` and `Flash` hold JSON text.
	Write := [Put(Str), Flash(Str), Forget]
}
