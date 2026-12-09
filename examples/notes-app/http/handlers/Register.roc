import pf.Auth
import pf.Hash
import pf.Inertia
import pf.Laravel
import pf.Redirect
import pf.Request
import ../../models/User as User

## Breeze: `RegisteredUserController`.
Register := [].{
	create! : Request => Try(Inertia.Page, Laravel.Error)
	create! = |_request| Ok(Inertia.render("Auth/Register", {}))

	store! : Request => Try(Redirect, Laravel.Error)
	store! = |request| {
		form : { name : Str, email : Str, password : Str }
		form = request.validate_with!({
			name: [Required, String, Max(255)],
			email: [Required, String, Email, Max(255), Unique("users", "email")],
			password: [Required, String, Min(8), Confirmed],
		})?
		user = User.create!({
			name: form.name,
			email: form.email,
			email_verified_at: Null,
			password: Hash.make!(form.password)?,
		})?
		Auth.login!(user)?
		Ok(Redirect.route("notes.index", {}))
	}
}
