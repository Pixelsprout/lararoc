import pf.Migration
import pf.Schema
import pf.Table

M2026_12_06_000000_create_notes_table := [].{
	migration : Migration
	migration = Migration.new("2026_12_06_000000_create_notes_table", [
		Schema.create("notes", [
			Table.id(),
			Table.foreign_id("user_id").constrained().cascade_on_delete(),
			Table.string("title"),
			Table.text("body").nullable(),
			Table.timestamps(),
		]),
	])
}
