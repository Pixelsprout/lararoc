## A validation rule of `Request.validate!`. The host maps each tag to one `laravel-rust` rule.
## `Max` and `Min` measure the length of a string.
Rule := [Required, Nullable, String, Email, Max(U64), Min(U64), Confirmed, Unique(Str, Str)].{
	## The Laravel text of the rule, which the host reads.
	to_str : Rule -> Str
	to_str = |rule| match rule {
		Required => "required"
		Nullable => "nullable"
		String => "string"
		Email => "email"
		Max(length) => "max:${length.to_str()}"
		Min(length) => "min:${length.to_str()}"
		Confirmed => "confirmed"
		Unique(table, column) => "unique:${table},${column}"
	}

	## The rule set as the JSON list `[{ field, rules }]` that the host reads, and its field
	## names. Err names each part that is not a rule.
	encode : rules -> Try({ text : Str, fields : List(Str) }, Str)
		where [rules.encoder_for : Format -> Encoder(rules)]
	encode = |rules| {
		Rules : rules
		match Rules.encoder_for(Format.Rules)(rules, State.{ fields: [], record: Bool.False, in_tag: Bool.False, args: [], problems: [] }) {
			Ok(state) =>
				if state.problems.is_empty() {
					Ok({
						text: Json.to_str(state.fields.map(|entry| { field: entry.field, rules: entry.rules.map(to_str) })),
						fields: state.fields.map(|entry| entry.field),
					})
				} else {
					Err(Str.join_with(state.problems, "; "))
				}
		}
	}

	encoder_for : Format -> (Rule, State -> Try(State, []))
	encoder_for = |_| |rule, state| Ok(add(state, rule))

	Encoder(a) : a, State -> Try(State, [])

	## A rule that an app writes in a rule set is a plain tag, so the format reads its name and
	## its payloads, and `from_tag` checks them.
	State := {
		fields : List({ field : Str, rules : List(Rule) }),
		record : Bool,
		in_tag : Bool,
		args : List(Arg),
		problems : List(Str),
	}

	Arg : [Number(Dec), Text(Str), Other]

	Format := [Rules].{
		rename_field : Format, Str -> Str
		rename_field = |_, name| name

		encode_record : State, U64, (State, (State, Str, (State -> Try(State, err)) -> Try(State, err)) -> Try(State, err)) -> Try(State, err)
		encode_record = |state, _, write_fields|
			if state.in_tag {
				Ok({ ..state, args: state.args.append(Other) })
			} else if state.record {
				Ok(problem(state, "a rule set has one level of fields"))
			} else {
				write_fields({ ..state, record: Bool.True }, |current, name, write_value| write_value({ ..current, fields: current.fields.append({ field: name, rules: [] }) }))
			}

		encode_list : State, U64, (State, (State, (State -> Try(State, err)) -> Try(State, err)) -> Try(State, err)) -> Try(State, err)
		encode_list = |state, _, write_items|
			if state.in_tag {
				Ok({ ..state, args: state.args.append(Other) })
			} else {
				write_items(state, |current, write_item| write_item(current))
			}

		encode_tag : State, Str, U64, (State, (State, (State -> Try(State, err)) -> Try(State, err)) -> Try(State, err)) -> Try(State, err)
		encode_tag = |state, tag, _, write_payloads|
			if state.in_tag {
				Ok({ ..state, args: state.args.append(Other) })
			} else {
				written = write_payloads({ ..state, in_tag: Bool.True, args: [] }, |current, write_payload| write_payload(current))?
				done = { ..written, in_tag: Bool.False, args: [] }
				match from_tag(tag, written.args) {
					Ok(rule) => Ok(add(done, rule))
					Err(text) => Ok(problem(done, text))
				}
			}

		encode_str : Str, State -> Try(State, _never_fails)
		encode_str = |value, state| Ok(argument(state, Text(value), "\"${value}\""))

		encode_dec : Dec, State -> Try(State, _never_fails)
		encode_dec = |value, state| Ok(argument(state, Number(value), value.to_str()))

		encode_u64 : U64, State -> Try(State, _never_fails)
		encode_u64 = |value, state| Ok(argument(state, Number(value.to_dec()), value.to_str()))

		encode_i64 : I64, State -> Try(State, _never_fails)
		encode_i64 = |value, state| Ok(argument(state, Number(value.to_dec()), value.to_str()))
	}

	argument : State, Arg, Str -> State
	argument = |state, arg, shown|
		if state.in_tag {
			{ ..state, args: state.args.append(arg) }
		} else {
			problem(state, "${shown} is not a rule; write a tag such as Required")
		}

	add : State, Rule -> State
	add = |state, rule| match state.fields.last() {
		Ok(entry) => { ..state, fields: state.fields.drop_last(1).append({ ..entry, rules: entry.rules.append(rule) }) }
		Err(_) => problem(state, "the rules are not a record; write { title: [Required] }")
	}

	problem : State, Str -> State
	problem = |state, text| {
		field = match state.fields.last() {
			Ok(entry) => " on the field `${entry.field}`"
			Err(_) => ""
		}
		{ ..state, problems: state.problems.append("${text}${field}") }
	}

	from_tag : Str, List(Arg) -> Try(Rule, Str)
	from_tag = |tag, args| match tag {
		"Required" => bare(Required, tag, args)
		"Nullable" => bare(Nullable, tag, args)
		"String" => bare(String, tag, args)
		"Email" => bare(Email, tag, args)
		"Confirmed" => bare(Confirmed, tag, args)
		"Max" => whole(args).map_ok(|n| Max(n)).map_err(|_| "Max takes one whole number, such as Max(255)")
		"Min" => whole(args).map_ok(|n| Min(n)).map_err(|_| "Min takes one whole number, such as Min(8)")
		"Unique" => match args {
			[Text(table), Text(column)] => Ok(Unique(table, column))
			_ => Err("Unique takes a table and a column, such as Unique(\"users\", \"email\")")
		}
		_ => Err("${tag} is not a rule")
	}

	bare : Rule, Str, List(Arg) -> Try(Rule, Str)
	bare = |rule, tag, args| if args.is_empty() Ok(rule) else Err("${tag} takes no value")

	whole : List(Arg) -> Try(U64, [NotASize])
	whole = |args| match args {
		[Number(value)] =>
			if value.floor() == value {
				value.to_u64_try().map_err(|_| NotASize)
			} else {
				Err(NotASize)
			}
		_ => Err(NotASize)
	}
}

expect {
	every = Rule.encode({ title: [Required, Nullable, String, Email, Max(255), Min(8), Confirmed, Unique("users", "email")] })
	every.map_ok(|set| set.text) == Ok("[{\"field\":\"title\",\"rules\":[\"required\",\"nullable\",\"string\",\"email\",\"max:255\",\"min:8\",\"confirmed\",\"unique:users,email\"]}]")
}

expect {
	typed : List(Rule)
	typed = [Required, Nullable, String, Email, Max(255), Min(8), Confirmed, Unique("users", "email")]
	Rule.encode({ title: typed }).map_ok(|set| set.text) == Ok("[{\"field\":\"title\",\"rules\":[\"required\",\"nullable\",\"string\",\"email\",\"max:255\",\"min:8\",\"confirmed\",\"unique:users,email\"]}]")
}

expect Rule.encode({ body: [Nullable, String], title: [Required] }).map_ok(|set| set.text) == Ok("[{\"field\":\"body\",\"rules\":[\"nullable\",\"string\"]},{\"field\":\"title\",\"rules\":[\"required\"]}]")
expect Rule.encode({ title: [Requird] }).map_ok(|set| set.text) == Err("Requird is not a rule on the field `title`")
expect Rule.encode({ title: [Max(2.5)] }).map_ok(|set| set.text) == Err("Max takes one whole number, such as Max(255) on the field `title`")
expect Rule.encode({ title: [Max(-1)] }).map_ok(|set| set.text) == Err("Max takes one whole number, such as Max(255) on the field `title`")
expect Rule.encode({ title: [Unique("users")] }).map_ok(|set| set.text) == Err("Unique takes a table and a column, such as Unique(\"users\", \"email\") on the field `title`")
expect Rule.encode({ title: [Required(1)] }).map_ok(|set| set.text) == Err("Required takes no value on the field `title`")
expect Rule.encode({ title: [Required], body: [Nullable] }).map_ok(|set| set.fields) == Ok(["body", "title"])
