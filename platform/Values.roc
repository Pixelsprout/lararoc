import Row

## The write format. The compiler-derived `encoder_for` of a record drives it, and the
## result is one column and cell pair per field.
Values := [].{
	Pair : { column : Str, cell : Row.Cell }

	State := { column : Str, out : List(Pair) }

	Format := [Pairs].{
		rename_field : Format, Str -> Str
		rename_field = |_, name| name

		encode_record : State, U64, (State, (State, Str, (State -> Try(State, err)) -> Try(State, err)) -> Try(State, err)) -> Try(State, err)
		encode_record = |state, _, write_fields|
			write_fields(state, |current, name, write_value| write_value({ ..current, column: name }))

		encode_i64 : I64, State -> Try(State, _never_fails)
		encode_i64 = |value, state| Ok(put(state, BigInteger(value)))

		encode_dec : Dec, State -> Try(State, _never_fails)
		encode_dec = |value, state| Ok(put(state, Row.from_dec(value)))

		encode_str : Str, State -> Try(State, _never_fails)
		encode_str = |value, state| Ok(put(state, Text(value)))

		encode_bool : Bool, State -> Try(State, _never_fails)
		encode_bool = |value, state| Ok(put(state, Boolean(value)))

		encode_null : State -> Try(State, _never_fails)
		encode_null = |state| Ok(put(state, Null))

		## Only `Timestamp.encoder_for` calls it. The builtin `Json` has no such method.
		encode_timestamp : Row.Instant, State -> Try(State, _never_fails)
		encode_timestamp = |value, state| Ok(put(state, Timestamp(value)))

		## Only `PasswordHash.encoder_for` calls it. The builtin `Json` has no such method, so a
		## record with a `PasswordHash` field is a write value and never a prop.
		encode_password_hash : Str, State -> Try(State, _never_fails)
		encode_password_hash = |value, state| Ok(put(state, Text(value)))
	}

	put : State, Row.Cell -> State
	put = |state, cell| { ..state, out: state.out.append({ column: state.column, cell }) }

	Encoder(a) : a, State -> Try(State, [])

	## A scalar also has an encoder for this format, and `{ email }` is a block in Roc, not a
	## record. The derived record encoder gives a field the state type of the record, so the
	## compiler cannot refuse a scalar. A cell with no column name shows that case.
	pairs : Encoder(a), a -> Try(List(Pair), [NotARecord])
	pairs = |encode, value| match encode(value, State.{ column: "", out: [] }) {
		Ok(state) => if (state.out.any(|pair| pair.column == "")) Err(NotARecord) else Ok(state.out)
	}
}
