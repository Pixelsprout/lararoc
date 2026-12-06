import pf.Laravel
import pf.Redirect
import pf.Request
import pf.Response

Users := [].{
	show! : Request => Try(Response, Laravel.Error)
	show! = |request| match request.route("id") {
		Ok(id) => Ok(Response.json({ id: id }))
		Err(NotFound) => Laravel.abort(404)
	}

	redirect! : Request => Try(Response, Laravel.Error)
	redirect! = |request| match request.route("id") {
		Ok(id) => Ok(Redirect.route("users.show", { id: id }))
		Err(NotFound) => Laravel.abort(404)
	}

	store! : Request => Try(Response, Laravel.Error)
	store! = |_request| Ok(Response.text("made").status(201).header("X-Proof", "yes"))

	echo! : Request => Try(Response, Laravel.Error)
	echo! = |request| {
		name = request.input("name") ?? "none"
		password = request.input("password") ?? "none"
		header = request.header("X-Missing") ?? "none"
		Ok(Response.json({ name: name, password: password, header: header }))
	}
}
