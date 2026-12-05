RememberToken := { token : Str }.{
	parser_for : fmt -> (state -> Try({ value : RememberToken, rest : state }, err))
		where [fmt.parse_str : fmt, state -> Try({ value : Str, rest : state }, err)]
	parser_for = |fmt| {
		Fmt : fmt
		|state| {
			parsed = Fmt.parse_str(fmt, state)?
			Ok({ value: RememberToken.{ token: parsed.value }, rest: parsed.rest })
		}
	}
}
