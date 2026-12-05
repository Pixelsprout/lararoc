import Row
import Values

## Hosted effects. An app imports the subsystem modules, not this one.
## An `Err` is the handle of a `Laravel.Failure`.
HostDb := [].{

	## The first row that matches every pair, as cells in the order of the columns. No row is an empty list.
	first! : Str, List(Values.Pair), List(Row.Column) => Try(List(List(Row.Cell)), U64)

	## Inserts one row, fills the timestamps, and reads the new row back.
	create! : Str, List(Values.Pair), List(Row.Column) => Try(List(Row.Cell), U64)
	begin! : {} => Try({}, U64)
	commit! : {} => Try({}, U64)
	rollback! : {} => Try({}, U64)
}
