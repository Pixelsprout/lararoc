import HostAuth
import Laravel
import Row

## The session guard declaration and the guard effects. The host writes the user type and the
## provider, and keeps every column of the provider in the user row.
Auth := [].{

	## The table and the columns of a model, read from its `parser_for` and `table`.
	Provider(a) := { table : Str, columns : List(GuardColumn) }

	## `kind` is the name of a `Row.Kind` tag.
	GuardColumn : { name : Str, kind : Str }

	Guard := [NoGuard, Session({ table : Str, columns : List(GuardColumn) })]

	provider : () -> Provider(a)
		where [
			a.parser_for : Row.Format -> Row.Parser(a),
			a.table : () -> Str,
		]
	provider = || {
		A : a
		columns = Row.probe(A.parser_for(Row.Format.Cells)).map(|column| { name: column.name, kind: kind_name(column.kind) })
		Provider.{ table: A.table(), columns }
	}

	session : Provider(a) -> Guard
	session = |p| Session({ table: p.table, columns: p.columns })

	none : Guard
	none = NoGuard

	## Logs in the user with the email and the password. A mismatch is the framework's
	## `InvalidInput` on `email`, which renders as a redirect back with the error, or a 422 JSON.
	attempt! : { email : Str, password : Str } => Try({}, Laravel.Error)
	attempt! = |credentials| done(HostAuth.attempt!(credentials.email, credentials.password))

	## Logs in the user row with this `id`, as Laravel `Auth::login($user)`.
	login! : { id : I64, ..others } => Try({}, Laravel.Error)
	login! = |user| done(HostAuth.login!(user.id))

	logout! : () => Try({}, Laravel.Error)
	logout! = || done(HostAuth.logout!({}))

	## A guest fails as the framework's unauthenticated error: a browser goes to the login page,
	## and a JSON client gets 401.
	id! : () => Try(I64, Laravel.Error)
	id! = || HostAuth.id!({}).map_err(host_failure)

	## The logged-in user, decoded from the row that the guard keeps. A model of a table that is
	## not the guard table fails.
	user! : () => Try(Try(a, [Guest]), Laravel.Error)
		where [
			a.parser_for : Row.Format -> Row.Parser(a),
			a.table : () -> Str,
		]
	user! = || {
		A : a
		parse = A.parser_for(Row.Format.Cells)
		columns = Row.probe(parse)
		rows = HostAuth.user!(A.table(), columns).map_err(host_failure)?
		match rows.first() {
			Ok(cells) => match Row.read(parse, columns, cells) {
				Ok(user) => Ok(Ok(user))
				Err(error) => Err(Framework(Laravel.Failure.from_message(Row.describe(error))))
			}
			Err(_) => Ok(Err(Guest))
		}
	}
}

kind_name : Row.Kind -> Str
kind_name = |kind| match kind {
	BigInteger => "BigInteger"
	Text => "Text"
	Boolean => "Boolean"
	Double => "Double"
	Timestamp => "Timestamp"
}

done : U64 -> Try({}, Laravel.Error)
done = |handle| if handle == 0 Ok({}) else Err(host_failure(handle))

host_failure : U64 -> Laravel.Error
host_failure = |handle| Framework(Laravel.Failure.from_host(handle))
