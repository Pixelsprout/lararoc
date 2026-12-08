import pf.Model

## The two columns that the benchmark route reads from the `posts` table of basic-crud-rust.
## A query chain selects only the fields of the model.
Post := {
	id : I64,
	title : Str,
}.{
	parser_for : _
	table = || "posts"

	query : Model.Query(Post)
	query = Model.query
}
