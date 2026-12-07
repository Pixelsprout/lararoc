import pf.Migration
import M0001_01_01_000000_create_users_table
import M0001_01_01_000001_create_cache_table
import M2026_12_06_000000_create_notes_table

Migrations := [].{
	all : List(Migration)
	all = [
		M0001_01_01_000000_create_users_table.migration,
		M0001_01_01_000001_create_cache_table.migration,
		M2026_12_06_000000_create_notes_table.migration,
	]
}
