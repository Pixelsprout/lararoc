Nullable(a) := [Null, Value(a)].{
	from_try : Try(a, _err) -> Nullable(a)
	from_try = |result| match result {
		Ok(value) => Value(value)
		Err(_) => Null
	}

	parser_for : fmt -> (state -> Try({ value : Nullable(a), rest : state }, err))
		where [
			a.parser_for : fmt -> (state -> Try({ value : a, rest : state }, err)),
			fmt.parse_null : fmt, state -> Try(state, err),
		]
	parser_for = |fmt| {
		A : a
		Fmt : fmt
		parse_inner = A.parser_for(fmt)

		|state| match Fmt.parse_null(fmt, state) {
			Ok(rest) => Ok({ value: Null, rest })
			Err(_) => {
				parsed = parse_inner(state)?
				Ok({ value: Value(parsed.value), rest: parsed.rest })
			}
		}
	}

	encoder_for : fmt -> (Nullable(a), state -> Try(state, err))
		where [
			a.encoder_for : fmt -> (a, state -> Try(state, err)),
			fmt.encode_null : state -> Try(state, err),
		]
	encoder_for = |fmt| {
		A : a
		Fmt : fmt
		encode_inner = A.encoder_for(fmt)

		|self, state| match self {
			Null => Fmt.encode_null(state)
			Value(value) => encode_inner(value, state)
		}
	}
}
