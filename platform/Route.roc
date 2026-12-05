import Laravel
import Middleware
import Problems
import Reply
import Request
import Response

Route := {
	method : Str,
	uri : Str,
	name : [Unnamed, Named(Str)],
	handler : Request => Try(Response, Laravel.Error),
	without : List(Middleware.BuiltIn),
}.{
	Handler : Request => Try(Response, Laravel.Error)

	limit : U64
	limit = 1024

	get : Str, Handler -> Route
	get = |uri, handler| on("GET", uri, handler)

	post : Str, Handler -> Route
	post = |uri, handler| on("POST", uri, handler)

	put : Str, Handler -> Route
	put = |uri, handler| on("PUT", uri, handler)

	patch : Str, Handler -> Route
	patch = |uri, handler| on("PATCH", uri, handler)

	delete : Str, Handler -> Route
	delete = |uri, handler| on("DELETE", uri, handler)

	## Every method.
	any : Str, Handler -> Route
	any = |uri, handler| on("ANY", uri, handler)

	fallback : Handler -> Route
	fallback = |handler| on("FALLBACK", "", handler)

	## Only a built-in middleware can be excluded, because an app middleware has no identity.
	without_middleware : Route, Middleware.BuiltIn -> Route
	without_middleware = |route, built_in| { ..route, without: route.without.append(built_in) }

	## A second `.name(..)` replaces the first.
	name : Route, Str -> Route
	name = |route, text| { ..route, name: Named(text) }

	run_for_host! : List(Route), U64, Request => Reply
	run_for_host! = |routes, index, request| match routes.get(index) {
		Ok(route) => match (route.handler)(request) {
			Ok(response) => Reply.from_response(response)
			Err(error) => Reply.from_error(error)
		}
		Err(_) => Reply.no_item("route")
	}

	## The route rules of the Application check, across both groups.
	problems : List(Route), List(Route) -> List(Str)
	problems = |web, api| {
		labelled = web.map(|route| { group: "web", prefix: "", route }).concat(api.map(|route| { group: "api", prefix: "/api", route }))
		var $named = []
		var $found = []
		for item in labelled {
			label = label_of(item.group, item.prefix, item.route)
			match item.route.name {
				Unnamed => {}
				Named(text) =>
					if text.is_empty() {
						$found = $found.append("${label} has an empty name")
					} else if item.route.method == "FALLBACK" {
						$found = $found.append("${label} has the name \"${text}\"; a fallback route cannot have a name")
					} else {
						$named = $named.append({ label, name: text })
					}
			}
		}
		$found
			.concat(Problems.repeated($named))
			.concat(Problems.too_many(labelled.len(), limit, "routes"))
	}
}

on : Str, Str, Route.Handler -> Route
on = |method, uri, handler| { method, uri, name: Unnamed, handler, without: [] }

label_of : Str, Str, Route -> Str
label_of = |group, prefix, route| {
	if route.method == "FALLBACK" {
		"${group}: fallback"
	} else {
		path = if prefix.is_empty() {
			route.uri
		} else if route.uri == "/" {
			prefix
		} else {
			"${prefix}${route.uri}"
		}
		"${group}: ${route.method} ${path}"
	}
}

ok! : Request => Try(Response, Laravel.Error)
ok! = |_request| Ok(Response.json({}))

expect Route.problems([Route.get("/", ok!).name("home"), Route.get("/a", ok!)], [Route.get("/b", ok!).name("b")]) == []

expect Route.problems([Route.get("/users", ok!).name("users.index")], [Route.get("/users", ok!).name("users.index")])
	== ["web: GET /users and api: GET /api/users both have the name \"users.index\""]

expect Route.problems([Route.fallback(ok!).name("missing")], [])
	== ["web: fallback has the name \"missing\"; a fallback route cannot have a name"]

expect Route.problems([], [Route.get("/", ok!).name("")]) == ["api: GET /api has an empty name"]

expect Route.problems(List.repeat(Route.get("/", ok!), 1000), List.repeat(Route.get("/", ok!), 25))
	== ["the app has 1025 routes; the limit is 1024"]

expect Route.problems([Route.post("/a", ok!).name("a"), Route.any("/a", ok!).name("a")], [])
	== ["web: POST /a and web: ANY /a both have the name \"a\""]

expect Route.fallback(ok!).without_middleware(PreventRequestForgery).without == [PreventRequestForgery]
