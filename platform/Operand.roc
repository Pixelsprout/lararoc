import Row

## The operator format. The compiler-derived `encoder_for` of an operator tag, such as `Ge(50)`
## or `In(["a", "b"])`, drives it. The result is the tag name and the cells of its payloads.
Operand := [].{
	## The app writes `In` and `NotIn`. The glue names a payload field after its tag, and `in`
	## is a Rust keyword, so the chain names them `InList` and `NotInList`.
	Operator : [
		Eq(Row.Cell),
		Ne(Row.Cell),
		Lt(Row.Cell),
		Le(Row.Cell),
		Gt(Row.Cell),
		Ge(Row.Cell),
		InList(List(Row.Cell)),
		NotInList(List(Row.Cell)),
		Between(Row.Cell, Row.Cell),
		Like(Str),
		IsNull,
		IsNotNull,
	]

	State := { tag : Str, cells : List(Row.Cell), lists : U64 }

	Format := [Operands].{
		encode_tag : State, Str, U64, (State, (State, (State -> Try(State, err)) -> Try(State, err)) -> Try(State, err)) -> Try(State, err)
		encode_tag = |state, name, _, write_payloads|
			write_payloads({ ..state, tag: name }, |current, write_value| write_value(current))

		encode_list : State, U64, (State, (State, (State -> Try(State, err)) -> Try(State, err)) -> Try(State, err)) -> Try(State, err)
		encode_list = |state, _, write_items|
			write_items({ ..state, lists: state.lists + 1 }, |current, write_value| write_value(current))

		encode_i64 : I64, State -> Try(State, _never_fails)
		encode_i64 = |value, state| Ok(put(state, BigInteger(value)))

		encode_dec : Dec, State -> Try(State, _never_fails)
		encode_dec = |value, state| Ok(put(state, Row.from_dec(value)))

		encode_f64 : F64, State -> Try(State, _never_fails)
		encode_f64 = |value, state| Ok(put(state, Double(value)))

		encode_str : Str, State -> Try(State, _never_fails)
		encode_str = |value, state| Ok(put(state, Text(value)))

		encode_bool : Bool, State -> Try(State, _never_fails)
		encode_bool = |value, state| Ok(put(state, Boolean(value)))

		encode_null : State -> Try(State, _never_fails)
		encode_null = |state| Ok(put(state, Null))

		encode_timestamp : Row.Instant, State -> Try(State, _never_fails)
		encode_timestamp = |value, state| Ok(put(state, Timestamp(value)))
	}

	put : State, Row.Cell -> State
	put = |state, cell| { ..state, cells: state.cells.append(cell) }

	Encoder(a) : a, State -> Try(State, [])

	## The operator, or a message that names the tag a `filter_by` call cannot use.
	operator : Encoder(op), op -> Try(Operator, Str)
	operator = |encode, value| match encode(value, State.{ tag: "", cells: [], lists: 0 }) {
		Ok(state) => match (state.tag, state.lists, state.cells) {
			("Eq", 0, [cell]) => Ok(Eq(cell))
			("Ne", 0, [cell]) => Ok(Ne(cell))
			("Lt", 0, [cell]) => Ok(Lt(cell))
			("Le", 0, [cell]) => Ok(Le(cell))
			("Gt", 0, [cell]) => Ok(Gt(cell))
			("Ge", 0, [cell]) => Ok(Ge(cell))
			("In", 1, cells) => Ok(InList(cells))
			("NotIn", 1, cells) => Ok(NotInList(cells))
			("Between", 0, [low, high]) => Ok(Between(low, high))
			("Like", 0, [Text(pattern)]) => Ok(Like(pattern))
			("IsNull", 0, []) => Ok(IsNull)
			("IsNotNull", 0, []) => Ok(IsNotNull)
			("", _, _) => Err("the operator of filter_by is not a tag; write an operator such as Eq(value)")
			(tag, _, _) => Err("filter_by has no operator ${tag} with this payload")
		}
	}
}
