import HostAuth
import Laravel
import Reply
import Request
import Row

## The session guard and token guard declarations, and the guard effects. The host writes the user
## type and the provider, and keeps every column of the provider in the user row.
Auth := [].{

	## The table and the columns of a model, read from its `parser_for` and `table`.
	Provider(a) := { table : Str, columns : List(GuardColumn) }

	## `kind` is the name of a `Row.Kind` tag.
	GuardColumn : { name : Str, kind : Str }

	Guard := [NoGuard, Session({ table : Str, columns : List(GuardColumn), token : [NoToken, Token(TokenUser)] })].{
		## Adds the token guard that `AuthenticateToken` runs. `Auth.none` has no guard table, so it
		## keeps no token guard, and the Application check reports each `AuthenticateToken` route.
		token : Guard, TokenUser -> Guard
		token = |guard, find!| match guard {
			NoGuard => NoGuard
			Session(declared) => Session({ ..declared, token: Token(find!) })
		}
	}

	## Finds the id of the logged-in user of a request from a token that the request carries, such
	## as a bearer token. The id is a row of the session guard's table.
	TokenUser : Request => Try(Try(I64, [Guest]), Laravel.Error)

	## The decision of a policy ability.
	Access : [Allow, Deny]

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
	session = |p| Session({ table: p.table, columns: p.columns, token: NoToken })

	token_guard : Guard -> [TokenGuard, NoTokenGuard]
	token_guard = |guard| match guard {
		Session({ token: Token(_), .. }) => TokenGuard
		_ => NoTokenGuard
	}

	run_token_for_host! : Guard, Request => Reply
	run_token_for_host! = |guard, request| match guard {
		Session({ token: Token(find!), .. }) => match find!(request) {
			Ok(Ok(id)) => Reply.user_id(id)
			Ok(Err(Guest)) => Reply.guest
			Err(error) => Reply.from_error(error)
		}
		_ => Reply.failure("the app has no token guard: set `auth: Auth.session(User.auth).token(...)`")
	}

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

	## Runs the ability with the logged-in user and the model. A deny, and a guest, fail as the
	## framework's 403 "This action is unauthorized.". A guest gets the 403 before the guard table
	## check of `Auth.user!`, and the ability does not run.
	authorize! : (u, m -> Access), m => Try({}, Laravel.Error)
		where [
			u.parser_for : Row.Format -> Row.Parser(u),
			u.table : () -> Str,
		]
	authorize! = |ability, model| {
		allowed =
			if HostAuth.check!({}).map_err(host_failure)? {
				match user!()? {
					Ok(user) => ability(user, model) == Allow
					Err(Guest) => Bool.False
				}
			} else {
				Bool.False
			}
		if allowed Ok({}) else Err(host_failure(HostAuth.deny!({})))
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
