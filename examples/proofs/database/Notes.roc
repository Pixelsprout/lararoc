import pf.Migration
import pf.Schema
import pf.Table

Notes := [].{
	migration : Migration
	migration = Migration.new("0001_01_01_000001_create_notes_table", [
		Schema.create("notes", [
			Table.id(),
			Table.string("title").unique(),
			Table.string("author"),
			Table.timestamps(),
		]),
	])
}
