import pf.Migration
import pf.Schema
import pf.Table

ApiTokens := [].{
	migration : Migration
	migration = Migration.new("0001_01_01_000002_create_api_tokens_table", [
		Schema.create("api_tokens", [
			Table.id(),
			Table.foreign_id("user_id"),
			Table.string("token").unique(),
			Table.timestamps(),
		]),
	])
}
