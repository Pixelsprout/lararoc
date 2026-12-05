import Row

## The session guard declaration. The host writes the user type and the provider.
Auth := [].{

	## The table and the column names of a model, read from its `parser_for` and `table`.
	Provider(a) := { table : Str, columns : List(Str) }

	Guard := [NoGuard, Session({ table : Str, columns : List(Str) })]

	provider : () -> Provider(a)
		where [
			a.parser_for : Row.Format -> Row.Parser(a),
			a.table : () -> Str,
		]
	provider = || {
		A : a
		Provider.{ table: A.table(), columns: Row.probe(A.parser_for(Row.Format.Cells)).map(|column| column.name) }
	}

	session : Provider(a) -> Guard
	session = |p| Session({ table: p.table, columns: p.columns })

	none : Guard
	none = NoGuard
}
