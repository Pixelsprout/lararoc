import pf.Auth
import pf.Model
import pf.Timestamp

ApiToken := {
	id : I64,
	user_id : I64,
	token : Str,
	created_at : Timestamp,
	updated_at : Timestamp,
}.{
	parser_for : _
	table = || "api_tokens"

	Fillable : { user_id : I64, token : Str }

	create! : Model.Create(ApiToken, Fillable)
	create! = Model.create!

	first_where! : Model.FirstWhere(ApiToken, _)
	first_where! = Model.first_where!

	## The token guard: the user of the request's bearer token.
	user! : Auth.TokenUser
	user! = |request| match request.bearer_token() {
		Ok(token) => match first_where!({ token: token })? {
			Ok(found) => Ok(Ok(found.user_id))
			Err(NotFound) => Ok(Err(Guest))
		}
		Err(NotFound) => Ok(Err(Guest))
	}
}
