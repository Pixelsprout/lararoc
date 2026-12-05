## An immutable snapshot of the request that the host builds before the call.
## The host sends header names in lower case.
Request := {
	method : Str,
	path : Str,
	headers : List(Field),
	params : List(Field),
	input : List(Field),
}.{
	Field : { name : Str, value : Str }

	method : Request -> Str
	method = |request| request.method

	path : Request -> Str
	path = |request| request.path

	## Header names match in any case.
	header : Request, Str -> Try(Str, [NotFound])
	header = |request, name| find(request.headers, name.with_ascii_lowercased())

	## A parameter of the matched route.
	route : Request, Str -> Try(Str, [NotFound])
	route = |request, name| find(request.params, name)

	## A value of the query string.
	input : Request, Str -> Try(Str, [NotFound])
	input = |request, name| find(request.input, name)
}

find : List(Request.Field), Str -> Try(Str, [NotFound])
find = |fields, name| match fields.find_first(|field| field.name == name) {
	Ok(field) => Ok(field.value)
	Err(_) => Err(NotFound)
}

sample : Request
sample = {
	method: "GET",
	path: "/users/5",
	headers: [{ name: "x-proof", value: "yes" }],
	params: [{ name: "id", value: "5" }],
	input: [{ name: "page", value: "2" }],
}

expect sample.header("X-Proof") == Ok("yes")
expect sample.header("x-other") == Err(NotFound)
expect sample.route("id") == Ok("5")
expect sample.route("page") == Err(NotFound)
expect sample.input("page") == Ok("2")
