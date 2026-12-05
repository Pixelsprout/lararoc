import Schema

Cache := [].{
	## The tables of the database cache store: `laravel::cache::tables!()`.
	tables : List(Schema)
	tables = [Schema.framework("cache")]
}
