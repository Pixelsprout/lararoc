import pf.Model

## A model whose table no migration creates, so each query fails in the framework.
MissingRow := { id : I64, name : Str }.{
	parser_for : _
	table = || "missing_rows"

	find! : Model.Find(MissingRow)
	find! = Model.find!

	query : Model.Query(MissingRow)
	query = Model.query
}
