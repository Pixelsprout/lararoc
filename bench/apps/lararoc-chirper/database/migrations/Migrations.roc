import pf.Migration
import M2026_11_17_000000_create_chirper_tables

Migrations := [].{
	all : List(Migration)
	all = [
		M2026_11_17_000000_create_chirper_tables.migration,
	]
}
