import pf.Migration
import pf.Schema
import pf.Table

M2026_11_17_000000_create_chirper_tables := [].{
	migration : Migration
	migration = Migration.new("2026_11_17_000000_create_chirper_tables", [
		Schema.create("authors", [
			Table.id(),
			Table.string("username"),
			Table.timestamps(),
		]),
		Schema.create("chirps", [
			Table.id(),
			Table.string("text"),
			Table.foreign_id("author_id").constrained(),
			Table.timestamps(),
		]),
	])
}
