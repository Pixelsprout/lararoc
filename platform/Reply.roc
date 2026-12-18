import Laravel
import Response

## The reply of a dispatch function to the host. `headers` is a JSON list of `{ name, value }`, or empty.
## `page_flash` is a JSON list of `{ key, value }`, with `value` as JSON text, or empty.
Reply := [
	Done,
	Asset({ status : U16, path : Str, headers : Str, page_flash : Str }),
	Bytes({ status : U16, body : List(U8), headers : Str, page_flash : Str }),
	Json({ status : U16, body : Str, headers : Str, page_flash : Str }),
	Inertia({ status : U16, component : Str, props : Str, headers : Str, page_flash : Str }),
	Text({ status : U16, text : Str, headers : Str, page_flash : Str }),
	RedirectPath({ status : U16, path : Str, headers : Str, page_flash : Str }),
	RedirectRoute({ status : U16, name : Str, params : Str, headers : Str, page_flash : Str }),
	RedirectIntended({ status : U16, name : Str, params : Str, headers : Str, page_flash : Str }),
	Downstream({ status : U16, headers : Str }),
	Shared(Str),
	Decision(Bool),
	## The token guard found the user with this id.
	UserId(I64),
	## The token guard found no user.
	Guest,
	Abort(U16),
	## `handle` is the host handle, or 0 with a `message`.
	Failure({ handle : U64, message : Str }),
].{
	from_try : Try({}, Laravel.Error) -> Reply
	from_try = |result| match result {
		Ok({}) => ok
		Err(error) => from_error(error)
	}

	from_error : Laravel.Error -> Reply
	from_error = |error| match error {
		Abort(status) => Abort(status)
		MissingEnv(name) => failure("missing env ${name}")
		Framework(framework) => {
			host = Laravel.Failure.to_host(framework)
			Failure({ handle: host.handle, message: host.message })
		}
	}

	from_response : Response -> Reply
	from_response = |response| {
		headers = if response.headers.is_empty() {
			""
		} else {
			Json.to_str(response.headers)
		}
		page_flash = if response.page_flash.is_empty() {
			""
		} else {
			Json.to_str(response.page_flash)
		}
		status = response.status
		match response.body {
			Asset(path) => Asset({ status, path, headers, page_flash })
			BytesBody(body) => Bytes({ status, body, headers, page_flash })
			JsonBody(body) => Json({ status, body, headers, page_flash })
			InertiaPage({ component, props }) => Inertia({ status, component, props, headers, page_flash })
			TextBody(text) => Text({ status, text, headers, page_flash })
			RedirectTo(path) => RedirectPath({ status, path, headers, page_flash })
			RedirectRoute({ name, params }) => RedirectRoute({ status, name, params, headers, page_flash })
			RedirectIntended({ name, params }) => RedirectIntended({ status, name, params, headers, page_flash })
			Downstream => Downstream({ status, headers })
		}
	}

	shared : Str -> Reply
	shared = |props| Shared(props)

	## True accepts a channel subscription, False refuses it.
	decision : Bool -> Reply
	decision = |accepted| Decision(accepted)

	user_id : I64 -> Reply
	user_id = |id| UserId(id)

	guest : Reply
	guest = Guest

	ok : Reply
	ok = Done

	failure : Str -> Reply
	failure = |message| Failure({ handle: 0, message })

	## The host asked for an index that the description does not have.
	no_item : Str -> Reply
	no_item = |item| failure("the host asked for a ${item} that does not exist")
}

expect match Reply.from_response(Response.text("made").status(201).header("X-Proof", "yes")) {
	Text({ status, text, headers, page_flash }) => page_flash == "" and status == 201 and text == "made" and headers == "[{\"name\":\"X-Proof\",\"value\":\"yes\"}]"
	_ => Bool.False
}

expect match Reply.from_response(Response.redirect_route("users.show", "{\"id\":\"7\"}")) {
	RedirectRoute({ status, name, params, headers, .. }) => headers == "" and status == 302 and name == "users.show" and params == "{\"id\":\"7\"}"
	_ => Bool.False
}

expect match Reply.from_response(Response.redirect_intended("dashboard", "{}")) {
	RedirectIntended({ status, name, params, .. }) => status == 302 and name == "dashboard" and params == "{}"
	_ => Bool.False
}

expect match Reply.from_response(Response.redirect_to("/notes").flash("toast", { message: "Saved." })) {
	RedirectPath({ page_flash, .. }) => page_flash == "[{\"key\":\"toast\",\"value\":\"{\\\"message\\\":\\\"Saved.\\\"}\"}]"
	_ => Bool.False
}

expect match Reply.from_response(Response.bytes([0, 255, 128], "application/cbor")) {
	Bytes({ body, headers, .. }) => body == [0, 255, 128] and headers == "[{\"name\":\"Content-Type\",\"value\":\"application/cbor\"}]"
	_ => Bool.False
}
