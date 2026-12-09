import HostDb
import HostRequest
import Laravel
import Query as QueryChain
import Row
import Values

## The generic model verbs. Each one finds the table from its result type.
Model := [].{
	Find(a) : I64 => Try(Try(a, [NotFound]), Laravel.Error)
	FindOrFail(a) : I64 => Try(a, Laravel.Error)
	FirstWhere(a, filter) : filter => Try(Try(a, [NotFound]), Laravel.Error)
	Create(a, fields) : fields => Try(a, Laravel.Error)
	Query(a) : () -> QueryChain(a)
	Update(a, fields) : a, fields => Try(a, Laravel.Error)
	Delete(a) : a => Try({}, Laravel.Error)

	find! : I64 => Try(Try(a, [NotFound]), Laravel.Error)
		where [
			a.parser_for : Row.Format -> Row.Parser(a),
			a.table : () -> Str,
		]
	find! = |id| {
		A : a
		first!(A.table(), [{ column: "id", cell: BigInteger(id) }], A.parser_for(Row.Format.Cells))
	}

	find_or_fail! : I64 => Try(a, Laravel.Error)
		where [
			a.parser_for : Row.Format -> Row.Parser(a),
			a.table : () -> Str,
		]
	find_or_fail! = |id| {
		A : a
		match first!(A.table(), [{ column: "id", cell: BigInteger(id) }], A.parser_for(Row.Format.Cells))? {
			Ok(model) => Ok(model)
			Err(NotFound) => Err(Abort(404))
		}
	}

	first_where! : filter => Try(Try(a, [NotFound]), Laravel.Error)
		where [
			filter.encoder_for : Values.Format -> Values.Encoder(filter),
			a.parser_for : Row.Format -> Row.Parser(a),
			a.table : () -> Str,
		]
	first_where! = |filter| {
		A : a
		Filter : filter
		pairs = Values.pairs(Filter.encoder_for(Values.Format.Pairs), filter).map_err(not_a_record)?
		first!(A.table(), pairs, A.parser_for(Row.Format.Cells))
	}

	create! : fields => Try(a, Laravel.Error)
		where [
			fields.encoder_for : Values.Format -> Values.Encoder(fields),
			a.parser_for : Row.Format -> Row.Parser(a),
			a.table : () -> Str,
		]
	create! = |fields| {
		A : a
		Fields : fields
		parse = A.parser_for(Row.Format.Cells)
		columns = Row.probe(parse)
		pairs = Values.pairs(Fields.encoder_for(Values.Format.Pairs), fields).map_err(not_a_record)?
		cells = HostDb.create!(A.table(), pairs, columns).map_err(host_failure)?
		Row.read(parse, columns, cells).map_err(|error| failure(Row.describe(error)))
	}

	## Starts a query chain on the table of the model. Each row parses as the model.
	query : () -> QueryChain(a)
		where [
			a.parser_for : Row.Format -> Row.Parser(a),
			a.table : () -> Str,
		]
	query = || {
		A : a
		QueryChain.new(A.table(), A.parser_for(Row.Format.Cells))
	}

	## Writes the fields to the row by its id and returns the row as the database holds it.
	update! : { id : I64, ..others }, fields => Try(a, Laravel.Error)
		where [
			fields.encoder_for : Values.Format -> Values.Encoder(fields),
			a.parser_for : Row.Format -> Row.Parser(a),
			a.table : () -> Str,
		]
	update! = |row, fields| {
		A : a
		Fields : fields
		parse = A.parser_for(Row.Format.Cells)
		columns = Row.probe(parse)
		pairs = Values.pairs(Fields.encoder_for(Values.Format.Pairs), fields).map_err(not_a_record)?
		cells = HostDb.update_row!(A.table(), row.id, pairs, columns).map_err(host_failure)?
		Row.read(parse, columns, cells).map_err(|error| failure(Row.describe(error)))
	}

	## Deletes the row by its id. A row that is gone is no failure.
	# Only `a` can carry the table here, and Roc 0.1.0 cannot also read a field of `a`, so the id is a method.
	delete! : a => Try({}, Laravel.Error)
		where [a.table : () -> Str, a.id : a -> I64]
	delete! = |row| {
		A : a
		chain = { table: A.table(), conditions: [{ column: "id", operator: Eq(BigInteger(row.id())) }], orders: [], limit: All, offset: 0 }
		_count = HostDb.delete!(chain).map_err(host_failure)?
		Ok({})
	}

	## Route model binding for `Request.model!`: the row with the id, which the host finds once
	## per request for the parameter.
	bound! : Str, I64 => Try(Try(a, [NotFound]), Laravel.Error)
		where [
			a.parser_for : Row.Format -> Row.Parser(a),
			a.table : () -> Str,
		]
	bound! = |parameter, id| {
		A : a
		parse = A.parser_for(Row.Format.Cells)
		columns = Row.probe(parse)
		rows = HostRequest.model!(parameter, A.table(), id, columns).map_err(host_failure)?
		read_first(parse, columns, rows)
	}

	first! : Str, List(Values.Pair), Row.Parser(a) => Try(Try(a, [NotFound]), Laravel.Error)
	first! = |table, pairs, parse| {
		columns = Row.probe(parse)
		rows = HostDb.first!(table, pairs, columns).map_err(host_failure)?
		read_first(parse, columns, rows)
	}

	read_first : Row.Parser(a), List(Row.Column), List(List(Row.Cell)) -> Try(Try(a, [NotFound]), Laravel.Error)
	read_first = |parse, columns, rows| match rows.first() {
		Ok(cells) => match Row.read(parse, columns, cells) {
			Ok(model) => Ok(Ok(model))
			Err(error) => Err(failure(Row.describe(error)))
		}
		Err(_) => Ok(Err(NotFound))
	}

	not_a_record : [NotARecord] -> Laravel.Error
	not_a_record = |_| failure("the value is not a record; write { email: email }, because { email } is a block")

	failure : Str -> Laravel.Error
	failure = |message| Framework(Laravel.Failure.from_message(message))

	host_failure : U64 -> Laravel.Error
	host_failure = |handle| Framework(Laravel.Failure.from_host(handle))
}
