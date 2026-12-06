import HostDb
import Laravel
import Operand
import Paginator
import Row
import Values

## A query chain on the table of one model. Each step is pure. A read verb runs the chain.
## A problem is a step that cannot become a condition, such as `filter("ann")`. The read verb
## fails with the first problem and sends no query.
Query(a) := {
	chain : HostDb.Chain,
	problems : List(Str),
	parse : Row.Parser(a),
}.{
	Operator : Operand.Operator
	Condition : HostDb.Condition
	Order : HostDb.Order
	Chain : HostDb.Chain

	new : Str, Row.Parser(a) -> Query(a)
	new = |table, parse| Query.{
		chain: { table, conditions: [], orders: [], limit: All, offset: 0 },
		problems: [],
		parse,
	}

	## Equalities, joined with AND, as `first_where!` takes them.
	filter : Query(a), filter -> Query(a)
		where [filter.encoder_for : Values.Format -> Values.Encoder(filter)]
	filter = |query, record| {
		Filter : filter
		match Values.pairs(Filter.encoder_for(Values.Format.Pairs), record) {
			Ok(pairs) => change(query, |chain| { ..chain, conditions: chain.conditions.concat(pairs.map(|pair| { column: pair.column, operator: Eq(pair.cell) })) })
			Err(NotARecord) => problem(query, "the filter is not a record; write { email: email }, because { email } is a block")
		}
	}

	## One condition with an operator tag. The tags copy the `laravel-rust` condition names:
	## `Eq`, `Ne`, `Lt`, `Le`, `Gt`, `Ge`, `In`, `NotIn`, `Between`, `Like`, `IsNull`, `IsNotNull`.
	## A closed tag union cannot type `IsNull`, because its value type never resolves, so the
	## operator is any tag and a wrong one is a problem at the first run.
	filter_by : Query(a), Str, op -> Query(a)
		where [op.encoder_for : Operand.Format -> Operand.Encoder(op)]
	filter_by = |query, column, operator| {
		Op : op
		match Operand.operator(Op.encoder_for(Operand.Format.Operands), operator) {
			Ok(cells) => change(query, |chain| { ..chain, conditions: chain.conditions.append({ column, operator: cells }) })
			Err(message) => problem(query, message)
		}
	}

	latest : Query(a) -> Query(a)
	latest = |query| order(query, "created_at", Desc)

	oldest : Query(a) -> Query(a)
	oldest = |query| order(query, "created_at", Asc)

	order_by : Query(a), Str -> Query(a)
	order_by = |query, column| order(query, column, Asc)

	order_by_desc : Query(a), Str -> Query(a)
	order_by_desc = |query, column| order(query, column, Desc)

	limit : Query(a), U64 -> Query(a)
	limit = |query, count| change(query, |chain| { ..chain, limit: Limit(count) })

	offset : Query(a), U64 -> Query(a)
	offset = |query, count| change(query, |chain| { ..chain, offset: count })

	get! : Query(a) => Try(List(a), Laravel.Error)
	get! = |query| {
		columns = Row.probe(query.parse)
		found = run!(query, columns, Get)?
		found.rows.map_try(|cells| Row.read(query.parse, columns, cells)).map_err(|error| failure(Row.describe(error)))
	}

	first! : Query(a) => Try(Try(a, [NotFound]), Laravel.Error)
	first! = |query| {
		columns = Row.probe(query.parse)
		found = run!(query, columns, First)?
		match found.rows.first() {
			Ok(cells) => match Row.read(query.parse, columns, cells) {
				Ok(model) => Ok(Ok(model))
				Err(error) => Err(failure(Row.describe(error)))
			}
			Err(_) => Ok(Err(NotFound))
		}
	}

	## With a limit or an offset, it counts the rows that the query returns, as `laravel-rust` does.
	count! : Query(a) => Try(U64, Laravel.Error)
	count! = |query| Ok(run!(query, [], Count)?.count)

	exists! : Query(a) => Try(Bool, Laravel.Error)
	exists! = |query| Ok(run!(query, [], Exists)?.count > 0)

	## Writes the fields to every row of the chain and returns the number of rows. It sets
	## `updated_at` unless the fields set it, as the `laravel-rust` mass update does. A chain with
	## an order, a limit, or an offset fails, because the builder refuses it.
	update! : Query(a), fields => Try(U64, Laravel.Error)
		where [fields.encoder_for : Values.Format -> Values.Encoder(fields)]
	update! = |query, fields| {
		Fields : fields
		pairs = Values.pairs(Fields.encoder_for(Values.Format.Pairs), fields).map_err(|_| failure("the fields of update! are not a record; write { title: title }, because { title } is a block"))?
		chain = checked(query)?
		HostDb.update!(chain, pairs, Row.probe(query.parse)).map_err(host_failure)
	}

	## Deletes every row of the chain and returns the number of rows.
	delete! : Query(a) => Try(U64, Laravel.Error)
	delete! = |query| HostDb.delete!(checked(query)?).map_err(host_failure)

	## Counts the rows of the chain without its limit and offset, then fetches page `page` of the
	## request. The `Paginator` values come from `laravel-rust`.
	paginate! : Query(a), U64 => Try(Paginator(a), Laravel.Error)
	paginate! = |query, per_page| {
		page = HostDb.current_page!({})
		size = if per_page == 0 1 else per_page
		total = change(query, |chain| { ..chain, limit: All, offset: 0 }).count!()?
		items = match page_rows(page, size, total) {
			Fetch(rows) => query.limit(rows.limit).offset(rows.offset).get!()?
			Skip => []
		}
		Ok(Paginator.from_host(HostDb.page!(total, size, page, items.len()), items))
	}

	## The limit and offset of page `page`, or `Skip` when the page starts at or past the total.
	## `page` and `per_page` are at least 1.
	page_rows : U64, U64, U64 -> [Fetch({ limit : U64, offset : U64 }), Skip]
	page_rows = |page, per_page, total| {
		pages = total // per_page + (if total % per_page > 0 1 else 0)
		if page <= pages Fetch({ limit: per_page, offset: (page - 1) * per_page }) else Skip
	}

	run! : Query(a), List(Row.Column), [Get, First, Count, Exists] => Try({ rows : List(List(Row.Cell)), count : U64 }, Laravel.Error)
	run! = |query, columns, verb| HostDb.query!(checked(query)?, columns, verb).map_err(host_failure)

	## The chain, or the first problem of a step.
	checked : Query(a) -> Try(HostDb.Chain, Laravel.Error)
	checked = |query| match query.problems.first() {
		Ok(message) => Err(failure(message))
		Err(_) => Ok(query.chain)
	}

	order : Query(a), Str, [Asc, Desc] -> Query(a)
	order = |query, column, direction| change(query, |chain| { ..chain, orders: chain.orders.append({ column, direction }) })

	problem : Query(a), Str -> Query(a)
	problem = |query, message| Query.{ chain: query.chain, problems: query.problems.append(message), parse: query.parse }

	change : Query(a), (HostDb.Chain -> HostDb.Chain) -> Query(a)
	change = |query, step| Query.{ chain: step(query.chain), problems: query.problems, parse: query.parse }

	failure : Str -> Laravel.Error
	failure = |message| Framework(Laravel.Failure.from_message(message))

	host_failure : U64 -> Laravel.Error
	host_failure = |handle| Framework(Laravel.Failure.from_host(handle))
}
