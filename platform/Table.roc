## One item of a table list: a column, a column group, or an index. The host calls the Laravel
## blueprint method of the same name, then each modifier in order.
Table := { kind : Str, name : Str, modifiers : List(Table.Modifier) }.{
	Modifier : { name : Str, value : U64 }

	id : () -> Table
	id = || item("id", "")

	increments : Str -> Table
	increments = |name| item("increments", name)

	big_increments : Str -> Table
	big_increments = |name| item("big_increments", name)

	integer : Str -> Table
	integer = |name| item("integer", name)

	big_integer : Str -> Table
	big_integer = |name| item("big_integer", name)

	small_integer : Str -> Table
	small_integer = |name| item("small_integer", name)

	tiny_integer : Str -> Table
	tiny_integer = |name| item("tiny_integer", name)

	float : Str -> Table
	float = |name| item("float", name)

	double : Str -> Table
	double = |name| item("double", name)

	boolean : Str -> Table
	boolean = |name| item("boolean", name)

	char : Str -> Table
	char = |name| item("char", name)

	string : Str -> Table
	string = |name| item("string", name)

	text : Str -> Table
	text = |name| item("text", name)

	medium_text : Str -> Table
	medium_text = |name| item("medium_text", name)

	long_text : Str -> Table
	long_text = |name| item("long_text", name)

	json : Str -> Table
	json = |name| item("json", name)

	date : Str -> Table
	date = |name| item("date", name)

	date_time : Str -> Table
	date_time = |name| item("date_time", name)

	time : Str -> Table
	time = |name| item("time", name)

	timestamp : Str -> Table
	timestamp = |name| item("timestamp", name)

	binary : Str -> Table
	binary = |name| item("binary", name)

	uuid : Str -> Table
	uuid = |name| item("uuid", name)

	ulid : Str -> Table
	ulid = |name| item("ulid", name)

	foreign_id : Str -> Table
	foreign_id = |name| item("foreign_id", name)

	remember_token : () -> Table
	remember_token = || item("remember_token", "")

	timestamps : () -> Table
	timestamps = || item("timestamps", "")

	soft_deletes : () -> Table
	soft_deletes = || item("soft_deletes", "")

	nullable : Table -> Table
	nullable = |table| modify(table, "nullable", 0)

	unique : Table -> Table
	unique = |table| modify(table, "unique", 0)

	primary : Table -> Table
	primary = |table| modify(table, "primary", 0)

	index : Table -> Table
	index = |table| modify(table, "index", 0)

	length : Table, U64 -> Table
	length = |table, value| modify(table, "length", value)

	unsigned : Table -> Table
	unsigned = |table| modify(table, "unsigned", 0)

	use_current : Table -> Table
	use_current = |table| modify(table, "use_current", 0)

	## Add a foreign key from a `foreign_id` column to the `id` of the table its name points to:
	## `user_id` references `users`. Column modifiers come before it, and key modifiers after it.
	constrained : Table -> Table
	constrained = |table| modify(table, "constrained", 0)

	## Delete this row when the row it references is deleted. It comes after `constrained`.
	cascade_on_delete : Table -> Table
	cascade_on_delete = |table| modify(table, "cascade_on_delete", 0)
}

item : Str, Str -> Table
item = |kind, name| { kind, name, modifiers: [] }

modify : Table, Str, U64 -> Table
modify = |table, name, value| { ..table, modifiers: table.modifiers.append({ name, value }) }

expect Table.string("ip_address").length(45).nullable().modifiers == [{ name: "length", value: 45 }, { name: "nullable", value: 0 }]

expect Table.foreign_id("user_id").constrained().cascade_on_delete().modifiers == [{ name: "constrained", value: 0 }, { name: "cascade_on_delete", value: 0 }]
