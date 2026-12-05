import Laravel
import Response

## The reply of a dispatch function to the host.
## kind: 0 json (status, a = body), 1 inertia (a = component, b = props), 2 text (a = text),
## 3 redirect (a = path and b empty, or a = route name and b = params JSON), 4 abort (status),
## 5 failure (failure = the host handle, or 0 and a = message), 6 shared props (a = props),
## 7 the response of `next.run!` (status). `headers` is a JSON list of `{ name, value }`, or empty.
Reply := { kind : U8, status : U16, a : Str, b : Str, failure : U64, headers : Str ?? "" }.{
	from_try : Try({}, Laravel.Error) -> Reply
	from_try = |result| match result {
		Ok({}) => ok
		Err(error) => from_error(error)
	}

	from_error : Laravel.Error -> Reply
	from_error = |error| match error {
		Abort(status) => { kind: 4, status, a: "", b: "", failure: 0 }
		MissingEnv(name) => failure("missing env ${name}")
		Framework(framework) => {
			host = Laravel.Failure.to_host(framework)
			{ kind: 5, status: 500, a: host.message, b: "", failure: host.handle }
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
			JsonBody(body) => { kind: 0, status, a: body, b: "", failure: 0, headers }
			InertiaPage({ component, props }) => { kind: 1, status, a: component, b: props, failure: 0, headers }
			TextBody(text) => { kind: 2, status, a: text, b: "", failure: 0, headers }
			RedirectTo(path) => { kind: 3, status, a: path, b: "", failure: 0, headers }
			RedirectRoute({ name, params }) => { kind: 3, status, a: name, b: params, failure: 0, headers }
			Downstream => { kind: 7, status, a: "", b: "", failure: 0, headers }
		}
	}

	shared : Str -> Reply
	shared = |props| { kind: 6, status: 200, a: props, b: "", failure: 0 }

	ok : Reply
	ok = { kind: 0, status: 200, a: "", b: "", failure: 0 }

	failure : Str -> Reply
	failure = |message| { kind: 5, status: 500, a: message, b: "", failure: 0 }

	## The host asked for an index that the description does not have.
	no_item : Str -> Reply
	no_item = |item| failure("the host asked for a ${item} that does not exist")
}

expect {
	reply = Reply.from_response(Response.text("made").status(201).header("X-Proof", "yes"))
	reply.kind == 2 and reply.status == 201 and reply.a == "made" and reply.headers == "[{\"name\":\"X-Proof\",\"value\":\"yes\"}]"
}

expect {
	reply = Reply.from_response(Response.redirect_route("users.show", "{\"id\":\"7\"}"))
	reply.kind == 3 and reply.status == 302 and reply.a == "users.show" and reply.b == "{\"id\":\"7\"}"
}
