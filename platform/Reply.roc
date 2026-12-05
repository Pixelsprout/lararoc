import Laravel
import Response

## The reply of a dispatch entry to the host.
## kind: 0 json (status, a = body), 1 inertia (a = component, b = props), 4 abort (status),
## 5 failure (failure = the host handle, or 0 and a = message), 6 shared props (a = props),
## 7 the response of `next.run!` (status)
Reply := { kind : U8, status : U16, a : Str, b : Str, failure : U64 }.{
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
	from_response = |response| match response {
		JsonBody({ status, body }) => { kind: 0, status, a: body, b: "", failure: 0 }
		InertiaPage({ component, props }) => { kind: 1, status: 200, a: component, b: props, failure: 0 }
		Downstream({ status }) => { kind: 7, status, a: "", b: "", failure: 0 }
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
