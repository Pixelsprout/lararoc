import Input
import Row

## Hosted effects. An app imports the subsystem modules, not this one.
HostRequest := [].{

	bytes! : {} => Try(List(U8), U64)

	## Validates the input of the current request with the JSON rule set of `Rule.encode`.
	## Ok holds each field of the rule set that has a value in the input. Err is a failure handle.
	validate! : Str => Try(List(Input.Field), U64)

	## Route model binding: the row with the id, as the route parameter names it, for a model of
	## the table and the columns. The request keeps the row until a write to the table, so a second
	## call for the same parameter runs no query. No row is an empty list. Err is a failure handle.
	model! : Str, Str, I64, List(Row.Column) => Try(List(List(Row.Cell)), U64)
}
