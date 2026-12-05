## Helpers for the Application check. Each problem is one line of the message, without the `- `.
Problems := [].{
	Named : { label : Str, name : Str }

	## Gives item n of the list the label "${noun} n".
	labelled : List(Str), Str -> List(Named)
	labelled = |texts, noun| texts.map_with_index(|name, index| { label: "${noun} ${(index + 1).to_str()}", name })

	## One problem for each item with an empty name, then one for each repeated name.
	names : List(Named) -> List(Str)
	names = |items| {
		empty = items.keep_if(|item| item.name.is_empty())
		empty.map(|item| "${item.label} has an empty name").concat(repeated(items.drop_if(|item| item.name.is_empty())))
	}

	## One problem for each item whose name an earlier item already has.
	repeated : List(Named) -> List(Str)
	repeated = |items| {
		var $seen = []
		var $problems = []
		for item in items {
			match $seen.find_first(|earlier| earlier.name == item.name) {
				Ok(earlier) => {
					$problems = $problems.append("${earlier.label} and ${item.label} both have the name \"${item.name}\"")
				}
				Err(_) => {
					$seen = $seen.append(item)
				}
			}
		}
		$problems
	}

	too_many : U64, U64, Str -> List(Str)
	too_many = |count, limit, plural| {
		if count > limit {
			["the app has ${count.to_str()} ${plural}; the limit is ${limit.to_str()}"]
		} else {
			[]
		}
	}

	## The message of a crash: a count line, then one `- ` line per problem.
	message : List(Str) -> Str
	message = |problems| {
		count = problems.len()
		noun = if count == 1 {
			"problem"
		} else {
			"problems"
		}
		lines = problems.map(|problem| "\n- ${problem}")
		"The Application has ${count.to_str()} ${noun}.${Str.join_with(lines, "")}"
	}
}

expect Problems.message(["a", "b"]) == "The Application has 2 problems.\n- a\n- b"
expect Problems.message(["a"]) == "The Application has 1 problem.\n- a"
expect Problems.repeated([{ label: "x", name: "n" }, { label: "y", name: "m" }, { label: "z", name: "n" }]) == ["x and z both have the name \"n\""]
expect Problems.too_many(1025, 1024, "routes") == ["the app has 1025 routes; the limit is 1024"]
expect Problems.too_many(1024, 1024, "routes") == []
expect Problems.names(Problems.labelled(["a", "", "a"], "test")) == ["test 2 has an empty name", "test 1 and test 3 both have the name \"a\""]
