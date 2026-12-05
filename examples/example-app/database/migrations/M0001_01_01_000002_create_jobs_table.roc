import pf.Migration
import pf.Queue

M0001_01_01_000002_create_jobs_table := [].{
	migration : Migration
	migration = Migration.new("0001_01_01_000002_create_jobs_table", Queue.tables)
}
