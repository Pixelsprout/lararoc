import Laravel
import Response

## The reply of a dispatch entry to the host.
## kind: 0 json (status, a = body), 1 inertia (a = component, b = props), 4 abort (status),
## 5 failure (a = message), 6 shared props (a = props), 7 the response of `next.run!` (status)
Reply := { kind : U8, status : U16, a : Str, b : Str }.{
	from_try : Try({}, Laravel.Error) -> Reply
	from_try = |result| match result {
		Ok({}) => ok
		Err(error) => from_error(error)
	}

	from_error : Laravel.Error -> Reply
	from_error = |error| match error {
		Abort(status) => { kind: 4, status, a: "", b: "" }
		MissingEnv(name) => failure("missing env ${name}")
		Framework(failure_value) => failure(failure_value.message)
	}

	from_response : Response -> Reply
	from_response = |response| match response {
		JsonBody({ status, body }) => { kind: 0, status, a: body, b: "" }
		InertiaPage({ component, props }) => { kind: 1, status: 200, a: component, b: props }
		Downstream({ status }) => { kind: 7, status, a: "", b: "" }
	}

	shared : Str -> Reply
	shared = |props| { kind: 6, status: 200, a: props, b: "" }

	ok : Reply
	ok = { kind: 0, status: 200, a: "", b: "" }

	failure : Str -> Reply
	failure = |message| { kind: 5, status: 500, a: message, b: "" }

	## The host asked for an index that the description does not have.
	no_item : Str -> Reply
	no_item = |item| failure("the host asked for a ${item} that does not exist")
}
