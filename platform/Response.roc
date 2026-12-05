## Pure data. The host builds the framework response from it.
Response := {
	status : U16,
	headers : List(Header),
	body : [
		JsonBody(Str),
		TextBody(Str),
		InertiaPage({ component : Str, props : Str }),
		RedirectTo(Str),
		RedirectRoute({ name : Str, params : Str }),
		## The response of `next.run!`. The host holds it, so Roc sees only the status.
		Downstream,
	],
}.{
	Header : { name : Str, value : Str }

	json : a -> Response where [a.Json.Encodable([])]
	json = |value| { status: 200, headers: [], body: JsonBody(Json.to_str(value)) }

	text : Str -> Response
	text = |value| { status: 200, headers: [], body: TextBody(value) }

	## For `Inertia.render`. `props` is JSON text.
	inertia : Str, Str -> Response
	inertia = |component, props| { status: 200, headers: [], body: InertiaPage({ component, props }) }

	## For `Next.run!`.
	downstream : U16 -> Response
	downstream = |code| { status: code, headers: [], body: Downstream }

	## For `Redirect.to`.
	redirect_to : Str -> Response
	redirect_to = |path| { status: 302, headers: [], body: RedirectTo(path) }

	## For `Redirect.route`. `params` is JSON text.
	redirect_route : Str, Str -> Response
	redirect_route = |name, params| { status: 302, headers: [], body: RedirectRoute({ name, params }) }

	status : Response, U16 -> Response
	status = |response, code| { ..response, status: code }

	## Adds a header. The framework keeps the last value of a repeated name.
	header : Response, Str, Str -> Response
	header = |response, name, value| { ..response, headers: response.headers.append({ name, value }) }
}

expect Response.text("made").status(201).status == 201

expect Response.text("made").header("X-One", "1").header("X-Two", "2").headers
	== [{ name: "X-One", value: "1" }, { name: "X-Two", value: "2" }]

expect Response.redirect_to("/home").status == 302
