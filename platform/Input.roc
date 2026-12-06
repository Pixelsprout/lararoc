import Row

## The format of validated input. The compiler-derived `parser_for` of the form record drives it.
## It reads each field of the record by name, so an absent field can still read as `Null`.
Input := [].{
	## A validated field and its value, as the host read it from the request input.
	Field : { name : Str, value : Row.Cell }

	Error : [NoRule(Str), Missing(Str), WrongType({ field : Str, expected : Str }), UnexpectedNull(Str)]

	State := {
		ruled : List(Str),
		fields : List(Field),
		at : U64,
		name : Str,
	}

	Format := [Fields].{
		rename_field : Format, Str -> Str
		rename_field = |_, name| name

		missing_field : Format, Str -> Error
		missing_field = |_, name| Missing(name)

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
		parse_record_field = |_, names, state| {
			all = List.from_iter(Encoding.FieldName.FieldNames.iter(names))
			match all.get(state.at) {
				Ok(field) => {
					name = Encoding.FieldName.name(field)
					if state.ruled.contains(name) {
						Ok(Field({ field, rest: { ..state, at: state.at + 1, name } }))
					} else {
						Err(NoRule(name))
					}
				}
				Err(_) => Ok(Done(state))
			}
		}

		parse_record_after_field : Format, State -> Try([Continue(State), Done(State)], Error)
		parse_record_after_field = |_, state| Ok(Continue(state))

		skip_record_field : Format, State -> Try(State, Error)
		skip_record_field = |_, state| Ok({ ..state, at: state.at + 1 })

		## An absent field reads as `Null`, as Laravel `validated()` leaves it out.
		parse_null : Format, State -> Try(State, Error)
		parse_null = |_, state| match value(state) {
			Ok(Null) | Err(Absent) => Ok(state)
			_ => Err(WrongType({ field: state.name, expected: "null" }))
		}

		parse_str : Format, State -> Try({ value : Str, rest : State }, Error)
		parse_str = |_, state| match value(state) {
			Ok(Text(text)) => Ok({ value: text, rest: state })
			other => Err(wrong(state, other, "text"))
		}

		parse_bool : Format, State -> Try({ value : Bool, rest : State }, Error)
		parse_bool = |_, state| match value(state) {
			Ok(Boolean(flag)) => Ok({ value: flag, rest: state })
			Ok(BigInteger(1)) | Ok(Text("1")) | Ok(Text("true")) => Ok({ value: Bool.True, rest: state })
			Ok(BigInteger(0)) | Ok(Text("0")) | Ok(Text("false")) => Ok({ value: Bool.False, rest: state })
			other => Err(wrong(state, other, "a bool"))
		}

		parse_dec : Format, State -> Try({ value : Dec, rest : State }, Error)
		parse_dec = |_, state| match value(state) {
			Ok(BigInteger(number)) => Ok({ value: number.to_dec(), rest: state })
			Ok(Double(number)) => parsed(state, Dec.from_str(number.to_str()), "a number")
			Ok(Text(text)) => parsed(state, Dec.from_str(text), "a number")
			other => Err(wrong(state, other, "a number"))
		}

		parse_u8 : Format, State -> Try({ value : U8, rest : State }, Error)
		parse_u8 = |_, state| integer(state, U8.from_str)

		parse_i8 : Format, State -> Try({ value : I8, rest : State }, Error)
		parse_i8 = |_, state| integer(state, I8.from_str)

		parse_u16 : Format, State -> Try({ value : U16, rest : State }, Error)
		parse_u16 = |_, state| integer(state, U16.from_str)

		parse_i16 : Format, State -> Try({ value : I16, rest : State }, Error)
		parse_i16 = |_, state| integer(state, I16.from_str)

		parse_u32 : Format, State -> Try({ value : U32, rest : State }, Error)
		parse_u32 = |_, state| integer(state, U32.from_str)

		parse_i32 : Format, State -> Try({ value : I32, rest : State }, Error)
		parse_i32 = |_, state| integer(state, I32.from_str)

		parse_u64 : Format, State -> Try({ value : U64, rest : State }, Error)
		parse_u64 = |_, state| integer(state, U64.from_str)

		parse_i64 : Format, State -> Try({ value : I64, rest : State }, Error)
		parse_i64 = |_, state| integer(state, I64.from_str)

		parse_u128 : Format, State -> Try({ value : U128, rest : State }, Error)
		parse_u128 = |_, state| integer(state, U128.from_str)

		parse_i128 : Format, State -> Try({ value : I128, rest : State }, Error)
		parse_i128 = |_, state| integer(state, I128.from_str)
	}

	value : State -> Try(Row.Cell, [Absent])
	value = |state| match state.fields.find_first(|field| field.name == state.name) {
		Ok(field) => Ok(field.value)
		Err(_) => Err(Absent)
	}

	## A form body sends a number as text, and a JSON body as a number.
	integer : State, (Str -> Try(a, _err)) -> Try({ value : a, rest : State }, Error)
	integer = |state, from_str| match value(state) {
		Ok(BigInteger(number)) => parsed(state, from_str(number.to_str()), "an integer")
		Ok(Text(text)) => parsed(state, from_str(text), "an integer")
		other => Err(wrong(state, other, "an integer"))
	}

	parsed : State, Try(a, _err), Str -> Try({ value : a, rest : State }, Error)
	parsed = |state, result, expected| match result {
		Ok(number) => Ok({ value: number, rest: state })
		Err(_) => Err(WrongType({ field: state.name, expected }))
	}

	wrong : State, Try(Row.Cell, [Absent]), Str -> Error
	wrong = |state, found, expected| match found {
		Ok(Null) => UnexpectedNull(state.name)
		Err(Absent) => Missing(state.name)
		_ => WrongType({ field: state.name, expected })
	}

	describe : Error -> Str
	describe = |error| match error {
		NoRule(name) => "the form field `${name}` has no rule; add it to the rules of validate!"
		Missing(name) => "the form field `${name}` is not in the validated input; add Required, or make the field Nullable"
		WrongType({ field, expected }) => "the form field `${field}` is not ${expected}"
		UnexpectedNull(name) => "the form field `${name}` is null and the field is not Nullable"
	}

	Parser(a) : State -> Try({ value : a, rest : State }, Error)

	read : Parser(a), List(Str), List(Field) -> Try(a, Error)
	read = |parse, ruled, fields| {
		parsed_form = parse(State.{ ruled, fields, at: 0, name: "" })?
		Ok(parsed_form.value)
	}
}
