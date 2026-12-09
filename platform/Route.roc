import Inertia
import Laravel
import Middleware
import Problems
import Redirect
import Reply
import Request
import Response

Route := {
	method : Str,
	uri : Str,
	name : [Unnamed, Named(Str)],
	handler : Handler(Response),
	without : List(Middleware.BuiltIn),
	with_middleware : List(Middleware.RouteBuiltIn),
}.{
	## `out` is the outcome type, such as `Inertia.Page`, `Redirect`, or `Response`.
	Handler(out) : Request => Try(out, Laravel.Error)

	## Keep equal to `POOL_SIZE` in `host/src/routing.rs`.
	limit : U64
	limit = 1024

	get : Str, Handler(out) -> Route where [out.to_response : out -> Response]
	get = |uri, handler!| on("GET", uri, handler!)

	post : Str, Handler(out) -> Route where [out.to_response : out -> Response]
	post = |uri, handler!| on("POST", uri, handler!)

	put : Str, Handler(out) -> Route where [out.to_response : out -> Response]
	put = |uri, handler!| on("PUT", uri, handler!)

	patch : Str, Handler(out) -> Route where [out.to_response : out -> Response]
	patch = |uri, handler!| on("PATCH", uri, handler!)

	delete : Str, Handler(out) -> Route where [out.to_response : out -> Response]
	delete = |uri, handler!| on("DELETE", uri, handler!)

	## Every method.
	any : Str, Handler(out) -> Route where [out.to_response : out -> Response]
	any = |uri, handler!| on("ANY", uri, handler!)

	fallback : Handler(out) -> Route where [out.to_response : out -> Response]
	fallback = |handler!| on("FALLBACK", "", handler!)

	## Only a built-in middleware can be excluded, because an app middleware has no identity.
	without_middleware : Route, Middleware.BuiltIn -> Route
	without_middleware = |route, built_in| { ..route, without: route.without.append(built_in) }

	## Adds the tag after the tags that the route already has. A duplicate keeps the first.
	middleware : Route, Middleware.RouteBuiltIn -> Route
	middleware = |route, tag| { ..route, with_middleware: unique(route.with_middleware.append(tag)) }

	## Adds the tags before the tags that each route already has, so an outer group runs first.
	group : List(Middleware.RouteBuiltIn), List(Route) -> List(Route)
	group = |tags, routes| routes.map(|route| { ..route, with_middleware: unique(tags.concat(route.with_middleware)) })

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
	problems : List(Route), List(Route), [TokenGuard, NoTokenGuard] -> List(Str)
	problems = |web, api, token_guard| {
		labelled = web.map(|route| { group: "web", prefix: "", route }).concat(api.map(|route| { group: "api", prefix: "/api", route }))
		var $named = []
		var $fallbacks = []
		var $auth = []
		for item in labelled {
			label = label_of(item.group, item.prefix, item.route)
			has_session = item.group == "web" and !item.route.without.contains(StartSession)
			for tag in item.route.with_middleware {
				tag_name = Middleware.route_built_in_name(tag)
				if Middleware.needs_session(tag) and !has_session {
					$auth = $auth.append("${label} has the route middleware ${tag_name}, which needs the session of the web group")
				} else if !Middleware.needs_session(tag) and token_guard == NoTokenGuard {
					$auth = $auth.append("${label} has the route middleware ${tag_name}, and the app has no token guard: add one with Auth.session(...).token(...)")
				}
			}
			match item.route.name {
				Unnamed => {}
				Named(text) => {
					if item.route.method == "FALLBACK" and !text.is_empty() {
						$fallbacks = $fallbacks.append("${label} has the name \"${text}\"; a fallback route cannot have a name")
					} else {
						$named = $named.append({ label, name: text })
						if auth_pages.contains(text) and item.route.method != "GET" and item.route.method != "ANY" {
							$auth = $auth.append("${label} has the name \"${text}\", so it must be a GET or ANY route")
						}
					}
				}
			}
		}
		$fallbacks
			.concat($auth)
			.concat(Problems.names($named))
			.concat(Problems.too_many(labelled.len(), limit, "routes"))
	}
}

## The stored handler keeps one type, so one `List(Route)` holds every outcome type.
on : Str, Str, Route.Handler(out) -> Route where [out.to_response : out -> Response]
on = |method, uri, handler!| {
	erased! = |request| respond(handler!(request))
	{ method, uri, name: Unnamed, handler: erased!, without: [], with_middleware: [] }
}

respond : Try(out, Laravel.Error) -> Try(Response, Laravel.Error) where [out.to_response : out -> Response]
respond = |result| match result {
	Ok(out) => Ok(out.to_response())
	Err(error) => Err(error)
}

## Laravel `unique()`: the first of equal tags stays.
unique : List(Middleware.RouteBuiltIn) -> List(Middleware.RouteBuiltIn)
unique = |tags| tags.fold([], |kept, tag| if kept.contains(tag) { kept } else { kept.append(tag) })

## The host marks the routes with these names as the login and home pages.
auth_pages : List(Str)
auth_pages = ["login", "dashboard", "home"]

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

page! : Request => Try(Inertia.Page, Laravel.Error)
page! = |_request| Ok(Inertia.render("Notes/Index", {}).status(201))

redirect! : Request => Try(Redirect, Laravel.Error)
redirect! = |_request| Ok(Redirect.to("/notes"))

## Handlers are effectful, so a pure test reads what `respond` gives for the handler's result.
summary : Try(Response, Laravel.Error) -> Try({ status : U16, body : Str }, [Aborted(U16), Other])
summary = |result| match result {
	Ok(response) => match response.body {
		InertiaPage({ component, .. }) => Ok({ status: response.status, body: component })
		RedirectTo(path) => Ok({ status: response.status, body: path })
		JsonBody(json) => Ok({ status: response.status, body: json })
		_ => Err(Other)
	}
	Err(Abort(status)) => Err(Aborted(status))
	Err(_) => Err(Other)
}

expect summary(respond(Ok(Inertia.render("Notes/Index", {}).status(201)))) == Ok({ status: 201, body: "Notes/Index" })

expect summary(respond(Ok(Redirect.to("/notes")))) == Ok({ status: 302, body: "/notes" })

expect summary(respond(Ok(Response.json({})))) == Ok({ status: 200, body: "{}" })

expect {
	failed : Try(Inertia.Page, Laravel.Error)
	failed = Err(Abort(404))
	summary(respond(failed)) == Err(Aborted(404))
}

expect [
	Route.get("/notes", page!),
	Route.post("/notes", redirect!),
	Route.put("/notes", |_request| Ok(Redirect.to("/inline"))),
	Route.patch("/notes", ok!),
	Route.delete("/notes", redirect!),
	Route.any("/notes", page!),
	Route.fallback(|_request| Laravel.abort(404)),
].map(|route| route.method) == ["GET", "POST", "PUT", "PATCH", "DELETE", "ANY", "FALLBACK"]

expect Route.problems([Route.get("/", ok!).name("home"), Route.get("/a", ok!)], [Route.get("/b", ok!).name("b")], NoTokenGuard) == []

expect Route.problems([Route.get("/users", ok!).name("users.index")], [Route.get("/users", ok!).name("users.index")], NoTokenGuard)
	== ["web: GET /users and api: GET /api/users both have the name \"users.index\""]

expect Route.problems([Route.fallback(ok!).name("missing")], [], NoTokenGuard)
	== ["web: fallback has the name \"missing\"; a fallback route cannot have a name"]

expect Route.problems([], [Route.get("/", ok!).name("")], NoTokenGuard) == ["api: GET /api has an empty name"]

expect Route.problems(List.repeat(Route.get("/", ok!), 1000), List.repeat(Route.get("/", ok!), 25), NoTokenGuard)
	== ["the app has 1025 routes; the limit is 1024"]

expect Route.problems([Route.post("/a", ok!).name("a"), Route.any("/a", ok!).name("a")], [], NoTokenGuard)
	== ["web: POST /a and web: ANY /a both have the name \"a\""]

expect Route.fallback(ok!).without_middleware(PreventRequestForgery).without == [PreventRequestForgery]

expect Route.get("/", ok!).middleware(Authenticate).middleware(RedirectIfAuthenticated).with_middleware == [Authenticate, RedirectIfAuthenticated]

expect Route.get("/", ok!).middleware(Authenticate).middleware(Authenticate).with_middleware == [Authenticate]

expect Route.group([RedirectIfAuthenticated], Route.group([Authenticate], [Route.get("/", ok!)])).map(|route| route.with_middleware)
	== [[RedirectIfAuthenticated, Authenticate]]

expect Route.group([Authenticate], [Route.get("/", ok!).middleware(RedirectIfAuthenticated).middleware(Authenticate)]).map(|route| route.with_middleware)
	== [[Authenticate, RedirectIfAuthenticated]]

expect Route.group([Authenticate, Authenticate], [Route.get("/", ok!)]).map(|route| route.with_middleware) == [[Authenticate]]

expect Route.problems(Route.group([Authenticate], [Route.get("/notes", ok!)]), Route.group([Authenticate], [Route.get("/notes", ok!)]), NoTokenGuard)
	== ["api: GET /api/notes has the route middleware Authenticate, which needs the session of the web group"]

expect Route.problems([Route.get("/login", ok!).middleware(RedirectIfAuthenticated).without_middleware(StartSession)], [], NoTokenGuard)
	== ["web: GET /login has the route middleware RedirectIfAuthenticated, which needs the session of the web group"]

expect Route.problems([Route.get("/a", ok!).without_middleware(StartSession), Route.get("/b", ok!).middleware(Authenticate).without_middleware(PreventRequestForgery)], [], NoTokenGuard) == []

expect Route.problems([Route.post("/login", ok!).name("login"), Route.any("/home", ok!).name("home"), Route.put("/dashboard", ok!).name("dashboard")], [Route.post("/x", ok!).name("x")], NoTokenGuard)
	== [
		"web: POST /login has the name \"login\", so it must be a GET or ANY route",
		"web: PUT /dashboard has the name \"dashboard\", so it must be a GET or ANY route",
	]

expect Route.problems([], [Route.get("/notes", ok!).middleware(AuthenticateToken)], TokenGuard) == []

expect Route.problems([Route.get("/a", ok!).middleware(AuthenticateToken)], [Route.get("/notes", ok!).middleware(AuthenticateToken)], NoTokenGuard)
	== [
		"web: GET /a has the route middleware AuthenticateToken, and the app has no token guard: add one with Auth.session(...).token(...)",
		"api: GET /api/notes has the route middleware AuthenticateToken, and the app has no token guard: add one with Auth.session(...).token(...)",
	]

expect Route.problems([], [Route.get("/notes", ok!).middleware(AuthenticateToken).middleware(Authenticate).middleware(RedirectIfAuthenticated)], TokenGuard)
	== [
		"api: GET /api/notes has the route middleware Authenticate, which needs the session of the web group",
		"api: GET /api/notes has the route middleware RedirectIfAuthenticated, which needs the session of the web group",
	]
