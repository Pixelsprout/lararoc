import Problems
import Schema

## A migration is pure schema data. Roc does not run during `migrate`.
Migration := { name : Str, schemas : List(Schema) }.{
	limit : U64
	limit = 1024

	new : Str, List(Schema) -> Migration
	new = |name, schemas| { name, schemas }

	## The plain record that the host reads in `host/src/migrations.rs`.
	describe : Migration -> { name : Str, schemas : List({ operation : Str, table : Str, items : List({ kind : Str, name : Str, modifiers : List({ name : Str, value : U64 }) }) }) }
	describe = |migration| {
		name: migration.name,
		schemas: migration.schemas.map(|schema| {
			operation: schema.operation,
			table: schema.table,
			items: schema.items.map(|item| { kind: item.kind, name: item.name, modifiers: item.modifiers }),
		}),
	}

	## The migration rules of the Application check.
	problems : List(Migration) -> List(Str)
	problems = |migrations| {
		var $named = []
		var $found = []
		var $position = 0.U64
		for migration in migrations {
			$position = $position + 1
			label = "migration ${$position.to_str()}"
			if migration.name.is_empty() {
				$found = $found.append("${label} has an empty name")
			} else {
				$named = $named.append({ label, name: migration.name })
			}
		}
		$found
			.concat(Problems.repeated($named))
			.concat(Problems.too_many(migrations.len(), limit, "migrations"))
	}
}

migration : Str -> Migration
migration = |name| Migration.new(name, [])

expect Migration.problems([migration("a"), migration("b")]) == []
expect Migration.problems([migration("a"), migration("")]) == ["migration 2 has an empty name"]
expect Migration.problems([migration("a"), migration("b"), migration("a")]) == ["migration 1 and migration 3 both have the name \"a\""]
expect Migration.problems(List.repeat(migration("a"), 1025).map_with_index(|_m, i| migration("m${i.to_str()}")))
	== ["the app has 1025 migrations; the limit is 1024"]
