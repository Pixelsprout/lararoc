## Only `Hash.make!` and a row read create this value.
PasswordHash := { hash : Str }.{
	parser_for : fmt -> (state -> Try({ value : PasswordHash, rest : state }, err))
		where [fmt.parse_str : fmt, state -> Try({ value : Str, rest : state }, err)]
	parser_for = |fmt| {
		Fmt : fmt
		|state| {
			parsed = Fmt.parse_str(fmt, state)?
			Ok({ value: PasswordHash.{ hash: parsed.value }, rest: parsed.rest })
		}
	}

	encoder_for : fmt -> (PasswordHash, state -> Try(state, err))
		where [fmt.encode_password_hash : Str, state -> Try(state, err)]
	encoder_for = |_fmt| {
		Fmt : fmt
		|self, state| Fmt.encode_password_hash(self.hash, state)
	}
}
