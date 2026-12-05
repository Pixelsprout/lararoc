import Table

## One schema operation of a migration. The host replays it inside the migration's transaction.
Schema := { operation : Str, table : Str, items : List(Table) }.{
	create : Str, List(Table) -> Schema
	create = |name, items| { operation: "create", table: name, items }

	table : Str, List(Table) -> Schema
	table = |name, items| { operation: "table", table: name, items }

	drop : Str -> Schema
	drop = |name| { operation: "drop", table: name, items: [] }

	drop_if_exists : Str -> Schema
	drop_if_exists = |name| { operation: "drop_if_exists", table: name, items: [] }

	## A framework table list. The host calls the `migrate` function of the framework module.
	framework : Str -> Schema
	framework = |source| { operation: "framework", table: source, items: [] }
}
