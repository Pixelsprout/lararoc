import pf.Migration
import pf.Schema
import pf.Table

M0001_01_01_000000_create_users_table := [].{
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
		Schema.create("sessions", [
			Table.string("id").primary(),
			Table.big_integer("user_id").nullable().index(),
			Table.string("ip_address").length(45).nullable(),
			Table.text("user_agent").nullable(),
			Table.long_text("payload"),
			Table.timestamp("last_activity").index(),
		]),
	])
}
