import pf.Migration
import pf.Schema
import pf.Table

Users := [].{
	migration : Migration
	migration = Migration.new("0001_01_01_000000_create_users_table", [
		Schema.create("users", [
			Table.id(),
			Table.string("name"),
			Table.string("email").unique(),
			Table.timestamp("email_verified_at").nullable(),
			Table.string("password"),
			Table.remember_token(),
			Table.timestamps(),
		]),
	])
}
