import Laravel
import Problems
import Reply
import Request
import Response

Route := {
	method : Str,
	uri : Str,
	name : [Unnamed, Named(Str)],
	handler : Request => Try(Response, Laravel.Error),
}.{
	Handler : Request => Try(Response, Laravel.Error)

	limit : U64
	limit = 1024

	get : Str, Handler -> Route
	get = |uri, handler| { method: "GET", uri, name: Unnamed, handler }

	fallback : Handler -> Route
	fallback = |handler| { method: "FALLBACK", uri: "", name: Unnamed, handler }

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
