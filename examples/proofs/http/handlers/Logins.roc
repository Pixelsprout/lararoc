import pf.Auth
import pf.Hash
import pf.Laravel
import pf.Nullable
import pf.Redirect
import pf.Request
import pf.Response
import ../../models/Note as Note
import ../../models/User as User

Logins := [].{
	store! : Request => Try(Redirect, Laravel.Error)
	store! = |request| {
		credentials : { email : Str, password : Str }
		credentials = request.validate_with!({ email: [Required, String, Email], password: [Required, String] })?
		Auth.attempt!(credentials)?
		Ok(Redirect.intended("welcome", {}))
	}

	destroy! : Request => Try(Response, Laravel.Error)
	destroy! = |_request| {
		Auth.logout!()?
		Ok(Response.json({ logged_out: Bool.True }))
	}

	register! : Request => Try(Response, Laravel.Error)
	register! = |request| {
		form : { name : Str, email : Str, password : Str }
		form = request.validate_with!({ name: [Required, String], email: [Required, String, Email], password: [Required, String] })?
		user = User.create!({ name: form.name, email: form.email, email_verified_at: Null, password: Hash.make!(form.password)? })?
		Auth.login!(user)?
		Ok(Response.json({ registered: Bool.True }))
	}

	login_missing! : Request => Try(Response, Laravel.Error)
	login_missing! = |_request| {
		Auth.login!({ id: 4242 })?
		Ok(Response.json({}))
	}

	id! : Request => Try(Response, Laravel.Error)
	id! = |_request| {
		id = Auth.id!()?
		Ok(Response.json({ id: id }))
	}

	user! : Request => Try(Response, Laravel.Error)
	user! = |_request| {
		found : Try(User, [Guest])
		found = Auth.user!()?
		shown : { guest : Bool, id : Nullable(I64), name : Nullable(Str) }
		shown = match found {
			Ok(user) => { guest: Bool.False, id: Value(user.id), name: Value(user.name) }
			Err(Guest) => { guest: Bool.True, id: Null, name: Null }
		}
		Ok(Response.json(shown))
	}

	wrong_model! : Request => Try(Response, Laravel.Error)
	wrong_model! = |_request| {
		found : Try(Note, [Guest])
		found = Auth.user!()?
		Ok(Response.json({ guest: found.is_err() }))
	}
}
