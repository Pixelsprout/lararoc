import pf.Laravel
import pf.Request
import pf.Response
import pf.Url

Links := [].{
	show! : Request => Try(Response, Laravel.Error)
	show! = |_request| {
		user = Url.route!("users.show", { id: "5", page: "2" })?
		about = Url.to!("/about")
		Ok(Response.json({ user: user, about: about }))
	}

	unknown! : Request => Try(Response, Laravel.Error)
	unknown! = |_request| failure_of(Url.route!("no.such.route", {}))

	missing! : Request => Try(Response, Laravel.Error)
	missing! = |_request| failure_of(Url.route!("users.show", { page: "2" }))
}

failure_of : Try(Str, Laravel.Error) -> Try(Response, Laravel.Error)
failure_of = |result| match result {
	Ok(url) => Ok(Response.json({ url: url }))
	Err(Framework(_)) => Ok(Response.json({ failure: Bool.True }))
	Err(other) => Err(other)
}
