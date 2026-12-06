import Operand
import Row
import Values

## Hosted effects. An app imports the subsystem modules, not this one.
## An `Err` is the handle of a `Laravel.Failure`.
HostDb := [].{
	Condition : { column : Str, operator : Operand.Operator }

	Order : { column : Str, direction : [Asc, Desc] }

	## A model query chain as data. `Query` builds it.
	Chain : {
		table : Str,
		conditions : List(Condition),
		orders : List(Order),
		limit : [All, Limit(U64)],
		offset : U64,
	}

	## Runs a query chain. `Get` and `First` fill the rows, as cells in the order of the columns.
	## `Count` and `Exists` fill the count; for `Exists` it is 1 or 0.
	query! : Chain, List(Row.Column), [Get, First, Count, Exists] => Try({ rows : List(List(Row.Cell)), count : U64 }, U64)

	## The first row that matches every pair, as cells in the order of the columns. No row is an empty list.
	first! : Str, List(Values.Pair), List(Row.Column) => Try(List(List(Row.Cell)), U64)

	## Inserts one row, fills the timestamps, and reads the new row back.
	create! : Str, List(Values.Pair), List(Row.Column) => Try(List(Row.Cell), U64)
	begin! : {} => Try({}, U64)
	commit! : {} => Try({}, U64)
	rollback! : {} => Try({}, U64)
}
