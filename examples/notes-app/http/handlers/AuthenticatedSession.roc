import pf.Auth
import pf.Inertia
import pf.Laravel
import pf.Redirect
import pf.Request

## Breeze: `AuthenticatedSessionController`.
AuthenticatedSession := [].{
	create! : Request => Try(Inertia.Page, Laravel.Error)
	create! = |_request| Ok(Inertia.render("Auth/Login", {}))

	store! : Request => Try(Redirect, Laravel.Error)
	store! = |request| {
		credentials : { email : Str, password : Str }
		credentials = request.validate_with!({ email: [Required, String, Email], password: [Required, String] })?
		Auth.attempt!(credentials)?
		Ok(Redirect.intended("notes.index", {}))
	}

	destroy! : Request => Try(Redirect, Laravel.Error)
	destroy! = |_request| {
		Auth.logout!()?
		Ok(Redirect.to("/"))
	}
}
