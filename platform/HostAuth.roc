import Row

## Hosted effects. An app imports the subsystem modules, not this one.
## A `U64` result is 0, or the handle of the framework error. An `Err` is a handle.
HostAuth := [].{
	## The email, then the password.
	attempt! : Str, Str => U64

	login! : I64 => U64

	logout! : {} => U64

	id! : {} => Try(I64, U64)

	## Whether a user is logged in.
	check! : {} => Try(Bool, U64)

	## The table of the model, then its columns. The guest has no row. The one row of a user
	## holds the cells of the kept user row, in the order of the columns.
	user! : Str, List(Row.Column) => Try(List(List(Row.Cell)), U64)

	## The handle of the framework's 403 "This action is unauthorized.".
	deny! : {} => U64
}
