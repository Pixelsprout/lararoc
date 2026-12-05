import pf.Cache
import pf.Migration

M0001_01_01_000001_create_cache_table := [].{
	migration : Migration
	migration = Migration.new("0001_01_01_000001_create_cache_table", Cache.tables)
}
