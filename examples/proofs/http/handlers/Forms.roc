import pf.Inertia
import pf.Laravel
import pf.Nullable
import pf.Request
import pf.Response
import pf.Session

Forms := [].{
	create! : Request => Try(Inertia.Page, Laravel.Error)
	create! = |_request| Ok(Inertia.render("Notes/Create", {}))

	store! : Request => Try(Response, Laravel.Error)
	store! = |request| {
		form : { title : Str, body : Nullable(Str) }
		form = request.validate_with!({ title: [Required, String, Max(255)], body: [Nullable, String] })?
		Ok(Response.json(form))
	}

	register! : Request => Try(Response, Laravel.Error)
	register! = |request| {
		form : { name : Str, email : Str, password : Str }
		form = request.validate_with!({
			name: [Required, String, Max(255)],
			email: [Required, String, Email, Max(255), Unique("users", "email")],
			password: [Required, String, Min(8), Confirmed],
		})?
		Ok(Response.json({ name: form.name, email: form.email }))
	}

	## `extra` has no rule.
	unruled! : Request => Try(Response, Laravel.Error)
	unruled! = |request| {
		form : { title : Str, extra : Str }
		form = request.validate_with!({ title: [Required] })?
		Ok(Response.json(form))
	}

	numbers! : Request => Try(Response, Laravel.Error)
	numbers! = |request| {
		form : { count : I64, price : Dec, done : Bool }
		form = request.validate_with!({ count: [Required], price: [Required], done: [Required] })?
		Ok(Response.json(form))
	}

	## The flashed errors and old input of the previous request.
	state! : Request => Try(Response, Laravel.Error)
	state! = |_request| {
		title_errors : Try(List(Str), [NotFound])
		title_errors = Session.get!("errors.default.title")
		password_errors : Try(List(Str), [NotFound])
		password_errors = Session.get!("errors.default.password")
		email_errors : Try(List(Str), [NotFound])
		email_errors = Session.get!("errors.default.email")
		old_body : Try(Str, [NotFound])
		old_body = Session.get!("_old_input.body")
		old_email : Try(Str, [NotFound])
		old_email = Session.get!("_old_input.email")
		old_password : Try(Str, [NotFound])
		old_password = Session.get!("_old_input.password")
		Ok(Response.json({
			title_errors: Nullable.from_try(title_errors),
			password_errors: Nullable.from_try(password_errors),
			email_errors: Nullable.from_try(email_errors),
			old_body: Nullable.from_try(old_body),
			old_email: Nullable.from_try(old_email),
			old_password: Nullable.from_try(old_password),
		}))
	}
}
