import pf.Auth
import pf.PasswordHash
import pf.Timestamp

## A model of the users table with no remember_token column.
Guest := {
	id : I64,
	email : Str,
	password : PasswordHash,
	created_at : Timestamp,
}.{
	parser_for : _
	table = || "users"

	auth : Auth.Provider(Guest)
	auth = Auth.provider()
}
