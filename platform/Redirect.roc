import Response

## The outcome of a handler that redirects. It holds the response, so the header and page flash
## rules stay in `Response`.
Redirect :: { response : Response }.{
	to : Str -> Redirect
	to = |path| { response: Response.redirect_to(path) }

	## The host builds the URL when it converts the response. An unknown name or a missing
	## parameter then fails the request as a framework error.
	route : Str, params -> Redirect where [params.Json.Encodable([])]
	route = |name, params| { response: Response.redirect_route(name, Json.to_str(params)) }

	## The page that `Authenticate` kept when it sent a guest to log in, else the named route.
	## `params` are as `route` takes them.
	intended : Str, params -> Redirect where [params.Json.Encodable([])]
	intended = |name, params| { response: Response.redirect_intended(name, Json.to_str(params)) }

	status : Redirect, U16 -> Redirect
	status = |redirect, code| { response: redirect.response.status(code) }

	header : Redirect, Str, Str -> Redirect
	header = |redirect, name, value| { response: redirect.response.header(name, value) }

	flash : Redirect, Str, a -> Redirect where [a.Json.Encodable([])]
	flash = |redirect, key, value| { response: redirect.response.flash(key, value) }

	to_response : Redirect -> Response
	to_response = |redirect| redirect.response
}

expect {
	response = Redirect.route("notes.show", { note: 7.I64 }).flash("toast", "Saved.").to_response()
	response.status == 302
		and response.body == RedirectRoute({ name: "notes.show", params: "{\"note\":7}" })
		and response.page_flash == [{ key: "toast", value: "\"Saved.\"" }]
}

expect Redirect.to("/notes").status(303).to_response().body == RedirectTo("/notes")

expect Redirect.to("/notes").status(303).to_response().status == 303

expect Redirect.intended("notes.index", {}).header("X-Proof", "yes").to_response().headers == [{ name: "X-Proof", value: "yes" }]
