## The read format. The compiler-derived `parser_for` of a record drives it.
## Read mode decodes one row of cells. Probe mode reads the column names and kinds from the record type.
Row := [].{
	Cell : [Null, BigInteger(I64), Text(Str), Boolean(Bool), Double(F64), Timestamp(Instant)]

	## Seconds since the Unix epoch, and the nanoseconds of that second. An `I128` payload
	## gets a wrong Rust layout from `roc glue` 0.1.0.
	Instant : { seconds : I64, nanos : U32 }
	Kind : [BigInteger, Text, Boolean, Double, Timestamp]
	Column : { name : Str, kind : Kind }
	Error : [MissingColumn(Str), WrongType({ column : Str, expected : Kind }), UnexpectedNull(Str), ProbeNull]

	State := {
		probe : Bool,
		columns : List(Column),
		cells : List(Cell),
		at : U64,
		name : Str,
	}

	Format := [Cells].{
		rename_field : Format, Str -> Str
		rename_field = |_, name| name

		missing_field : Format, Str -> Error
		missing_field = |_, name| MissingColumn(name)

		parse_record_start : Format, State -> Try([Counted({ len : U64, rest : State }), Uncounted(State)], Error)
		parse_record_start = |_, state| Ok(Uncounted(state))

		parse_record_field : Format,
		Encoding.FieldName.FieldNames(_shape),
		State -> Try(
			[
				Field({ field : Encoding.FieldName(_shape), rest : State }),
				TryField({ name : Str, rest : State }),
				TryFieldCaseless({ name : Str, rest : State }),
				Continue(State),
				Done(State),
			],
			Error,
		)
		parse_record_field = |_, fields, state|
			if state.probe {
				all = List.from_iter(Encoding.FieldName.FieldNames.iter(fields))
				match all.get(state.at) {
					Ok(field) => Ok(Field({ field, rest: { ..state, at: state.at + 1, name: Encoding.FieldName.name(field) } }))
					Err(_) => Ok(Done(state))
				}
			} else {
				match state.columns.get(state.at) {
					Ok(column) => Ok(TryField({ name: column.name, rest: { ..state, name: column.name } }))
					Err(_) => Ok(Done(state))
				}
			}

		parse_record_after_field : Format, State -> Try([Continue(State), Done(State)], Error)
		parse_record_after_field = |_, state| Ok(Continue(state))

		skip_record_field : Format, State -> Try(State, Error)
		skip_record_field = |_, state| Ok({ ..state, at: state.at + 1 })

		parse_null : Format, State -> Try(State, Error)
		parse_null = |_, state|
			if state.probe {
				Err(ProbeNull)
			} else {
				match state.cells.get(state.at) {
					Ok(Null) => Ok({ ..state, at: state.at + 1 })
					_ => Err(WrongType({ column: state.name, expected: Text }))
				}
			}

		parse_i64 : Format, State -> Try({ value : I64, rest : State }, Error)
		parse_i64 = |_, state|
			if state.probe {
				Ok({ value: 0, rest: probed(state, BigInteger) })
			} else {
				match state.cells.get(state.at) {
					Ok(BigInteger(value)) => Ok({ value, rest: { ..state, at: state.at + 1 } })
					other => Err(wrong(state, other, BigInteger))
				}
			}

		parse_str : Format, State -> Try({ value : Str, rest : State }, Error)
		parse_str = |_, state|
			if state.probe {
				Ok({ value: "", rest: probed(state, Text) })
			} else {
				match state.cells.get(state.at) {
					Ok(Text(value)) => Ok({ value, rest: { ..state, at: state.at + 1 } })
					other => Err(wrong(state, other, Text))
				}
			}

		parse_bool : Format, State -> Try({ value : Bool, rest : State }, Error)
		parse_bool = |_, state|
			if state.probe {
				Ok({ value: Bool.False, rest: probed(state, Boolean) })
			} else {
				match state.cells.get(state.at) {
					Ok(Boolean(value)) => Ok({ value, rest: { ..state, at: state.at + 1 } })
					other => Err(wrong(state, other, Boolean))
				}
			}

		## Only `Timestamp.parser_for` calls it.
		parse_timestamp : Format, State -> Try({ value : Instant, rest : State }, Error)
		parse_timestamp = |_, state|
			if state.probe {
				Ok({ value: { seconds: 0, nanos: 0 }, rest: probed(state, Timestamp) })
			} else {
				match state.cells.get(state.at) {
					Ok(Timestamp(value)) => Ok({ value, rest: { ..state, at: state.at + 1 } })
					other => Err(wrong(state, other, Timestamp))
				}
			}
	}

	probed : State, Kind -> State
	probed = |state, kind| { ..state, columns: state.columns.append({ name: state.name, kind }) }

	wrong : State, Try(Cell, [OutOfBounds]), Kind -> Error
	wrong = |state, found, expected| match found {
		Ok(Null) => UnexpectedNull(state.name)
		_ => WrongType({ column: state.name, expected })
	}

	describe : Error -> Str
	describe = |error| match error {
		MissingColumn(name) => "the row has no column ${name}"
		WrongType({ column, expected: _ }) => "column ${column} holds a value of the wrong type"
		UnexpectedNull(name) => "column ${name} is NULL and the field is not Nullable"
		ProbeNull => "the probe failed"
	}

	Parser(a) : State -> Try({ value : a, rest : State }, Error)

	## A number literal, such as the 1 of `{ user_id: 1 }`, is a `Dec`. A whole number is an integer cell.
	from_dec : Dec -> Cell
	from_dec = |value| if value.trunc() == value BigInteger(value.to_i64_wrap()) else Double(value.to_f64())

	## The columns of a record type, with no row.
	probe : Parser(a) -> List(Column)
	probe = |parse| match parse(State.{ probe: Bool.True, columns: [], cells: [], at: 0, name: "" }) {
		Ok(parsed) => parsed.rest.columns
		Err(_) => []
	}

	read : Parser(a), List(Column), List(Cell) -> Try(a, Error)
	read = |parse, columns, cells| {
		parsed = parse(State.{ probe: Bool.False, columns, cells, at: 0, name: "" })?
		Ok(parsed.value)
	}
}
