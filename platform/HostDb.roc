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

	## Updates the rows of a chain and returns their count. The columns are those of the model:
	## the host sets `updated_at` if the model has it and the pairs do not.
	update! : Chain, List(Values.Pair), List(Row.Column) => Try(U64, U64)

	## Deletes the rows of a chain and returns their count.
	delete! : Chain => Try(U64, U64)

	## Updates the row with the id, as `update!` does, and reads it back. A row that is gone is an `Err`.
	update_row! : Str, I64, List(Values.Pair), List(Row.Column) => Try(List(Row.Cell), U64)

	## The values of the `laravel-rust` paginator except `data`. A null number is 0 and a null URL is "".
	Page : {
		current_page : U64,
		first_page_url : Str,
		from : U64,
		last_page : U64,
		last_page_url : Str,
		links : List({ url : Str, label : Str, page : U64, active : Bool }),
		next_page_url : Str,
		path : Str,
		per_page : U64,
		prev_page_url : Str,
		to : U64,
		total : U64,
	}

	## The page that the `page` query parameter asks for. A missing, zero, or non-numeric page is 1.
	current_page! : {} => U64

	## Builds the paginator for `count` items of page `current_page`: total, per_page, current_page, count.
	page! : U64, U64, U64, U64 => Page

	## The first row that matches every pair, as cells in the order of the columns. No row is an empty list.
	first! : Str, List(Values.Pair), List(Row.Column) => Try(List(List(Row.Cell)), U64)

	## Inserts one row, fills the timestamps, and reads the new row back.
	create! : Str, List(Values.Pair), List(Row.Column) => Try(List(Row.Cell), U64)
	begin! : {} => Try({}, U64)
	commit! : {} => Try({}, U64)
	rollback! : {} => Try({}, U64)
}
