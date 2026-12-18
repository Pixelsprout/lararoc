## Pure data. The host builds the framework response from it.
Response := {
	status : U16,
	headers : List(Header),
	## The page flash, in the order of the first `flash` of each key. Each value is JSON text.
	page_flash : List(PageFlashEntry),
	body : [
		JsonBody(Str),
		TextBody(Str),
		BytesBody(List(U8)),
		Asset(Str),
		InertiaPage({ component : Str, props : Str }),
		RedirectTo(Str),
		RedirectRoute({ name : Str, params : Str }),
		## The host pulls the page that `Authenticate` kept, else it builds the URL of the named route.
		RedirectIntended({ name : Str, params : Str }),
		## The response of `next.run!`. The host holds the body. `headers` holds every header of the
		## response, and the host sends the list that the middleware returns.
		Downstream,
	],
}.{
	Header : { name : Str, value : Str }

	PageFlashEntry : { key : Str, value : Str }

	json : a -> Response where [a.Json.Encodable([])]
	json = |value| { status: 200, headers: [], page_flash: [], body: JsonBody(Json.to_str(value)) }

	asset : Str -> Response
	asset = |path| { status: 200, headers: [], page_flash: [], body: Asset(path) }

	bytes : List(U8), Str -> Response
	bytes = |body, media_type| { status: 200, headers: [{ name: "Content-Type", value: media_type }], page_flash: [], body: BytesBody(body) }

	text : Str -> Response
	text = |value| { status: 200, headers: [], page_flash: [], body: TextBody(value) }

	## For `Inertia.render`. `props` is JSON text.
	inertia : Str, Str -> Response
	inertia = |component, props| { status: 200, headers: [], page_flash: [], body: InertiaPage({ component, props }) }

	## For `Next.run!`.
	downstream : U16, List(Header) -> Response
	downstream = |code, headers| { status: code, headers, page_flash: [], body: Downstream }

	## For `Redirect.to`.
	redirect_to : Str -> Response
	redirect_to = |path| { status: 302, headers: [], page_flash: [], body: RedirectTo(path) }

	## For `Redirect.route`. `params` is JSON text.
	redirect_route : Str, Str -> Response
	redirect_route = |name, params| { status: 302, headers: [], page_flash: [], body: RedirectRoute({ name, params }) }

	## For `Redirect.intended`. `params` is JSON text.
	redirect_intended : Str, Str -> Response
	redirect_intended = |name, params| { status: 302, headers: [], page_flash: [], body: RedirectIntended({ name, params }) }

	status : Response, U16 -> Response
	status = |response, code| { ..response, status: code }

	## Sets a header. It replaces each header of the same name, in any case.
	header : Response, Str, Str -> Response
	header = |response, name, value| {
		key = name.with_ascii_lowercased()
		{ ..response, headers: response.headers.keep_if(|old| old.name.with_ascii_lowercased() != key).append({ name, value }) }
	}

	## Adds a page flash entry: the next Inertia page shows the value in its `flash` field. A second
	## `flash` of the same key replaces the value.
	flash : Response, Str, a -> Response where [a.Json.Encodable([])]
	flash = |response, key, value| {
		entry = { key, value: Json.to_str(value) }
		page_flash = if response.page_flash.any(|old| old.key == key) {
			response.page_flash.map(|old| if old.key == key entry else old)
		} else {
			response.page_flash.append(entry)
		}
		{ ..response, page_flash }
	}

	## The first value of a header. Names match in any case.
	## For a route constructor: a handler can return a `Response` as its outcome.
	to_response : Response -> Response
	to_response = |response| response

	find_header : Response, Str -> Try(Str, [NotFound])
	find_header = |response, name| {
		key = name.with_ascii_lowercased()
		match response.headers.find_first(|field| field.name.with_ascii_lowercased() == key) {
			Ok(field) => Ok(field.value)
			Err(_) => Err(NotFound)
		}
	}
}

expect Response.text("made").status(201).status == 201

expect Response.text("made").header("X-One", "1").header("X-Two", "2").headers
	== [{ name: "X-One", value: "1" }, { name: "X-Two", value: "2" }]

expect Response.redirect_to("/home").status == 302

expect Response.text("made").header("X-One", "1").header("x-one", "2").headers == [{ name: "x-one", value: "2" }]

expect Response.downstream(200, [{ name: "set-cookie", value: "a" }, { name: "set-cookie", value: "b" }]).find_header("Set-Cookie") == Ok("a")

expect Response.text("made").find_header("X-None") == Err(NotFound)

expect Response.text("made").flash("toast", "first").flash("other", 1.U64).flash("toast", "last").page_flash
	== [{ key: "toast", value: "\"last\"" }, { key: "other", value: "1" }]
