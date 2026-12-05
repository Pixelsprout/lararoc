import Laravel
import Response

## The reply of a dispatch function to the host. `headers` is a JSON list of `{ name, value }`, or empty.
Reply := [
	Done,
	Json({ status : U16, body : Str, headers : Str }),
	Inertia({ status : U16, component : Str, props : Str, headers : Str }),
	Text({ status : U16, text : Str, headers : Str }),
	RedirectPath({ status : U16, path : Str, headers : Str }),
	RedirectRoute({ status : U16, name : Str, params : Str, headers : Str }),
	Downstream({ status : U16, headers : Str }),
	Shared(Str),
	Decision(Bool),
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
		status = response.status
		match response.body {
			JsonBody(body) => Json({ status, body, headers })
			InertiaPage({ component, props }) => Inertia({ status, component, props, headers })
			TextBody(text) => Text({ status, text, headers })
			RedirectTo(path) => RedirectPath({ status, path, headers })
			RedirectRoute({ name, params }) => RedirectRoute({ status, name, params, headers })
			Downstream => Downstream({ status, headers })
		}
	}

	shared : Str -> Reply
	shared = |props| Shared(props)

	## True accepts a channel subscription, False refuses it.
	decision : Bool -> Reply
	decision = |accepted| Decision(accepted)

	ok : Reply
	ok = Done

	failure : Str -> Reply
	failure = |message| Failure({ handle: 0, message })

	## The host asked for an index that the description does not have.
	no_item : Str -> Reply
	no_item = |item| failure("the host asked for a ${item} that does not exist")
}

expect match Reply.from_response(Response.text("made").status(201).header("X-Proof", "yes")) {
	Text({ status, text, headers }) => status == 201 and text == "made" and headers == "[{\"name\":\"X-Proof\",\"value\":\"yes\"}]"
	_ => Bool.False
}

expect match Reply.from_response(Response.redirect_route("users.show", "{\"id\":\"7\"}")) {
	RedirectRoute({ status, name, params, headers }) => headers == "" and status == 302 and name == "users.show" and params == "{\"id\":\"7\"}"
	_ => Bool.False
}
