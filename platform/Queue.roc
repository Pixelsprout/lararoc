import Schema

Queue := [].{
	## The tables of the database queue: `laravel::queue::tables!()`.
	tables : List(Schema)
	tables = [Schema.framework("queue")]
}
