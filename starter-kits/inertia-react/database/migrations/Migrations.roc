import pf.Migration
import M0001_01_01_000000_create_users_table
import M0001_01_01_000001_create_cache_table
import M0001_01_01_000002_create_jobs_table

Migrations := [].{
	all : List(Migration)
	all = [
		M0001_01_01_000000_create_users_table.migration,
		M0001_01_01_000001_create_cache_table.migration,
		M0001_01_01_000002_create_jobs_table.migration,
	]
}
