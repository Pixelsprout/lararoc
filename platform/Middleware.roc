import Laravel
import Next
import Reply
import Request
import Response

## An item of a middleware group. It has no identity, so a route cannot exclude it.
Middleware := [
	App((Request, Next => Try(Response, Laravel.Error))),
	Share({ share! : Request => Try(Str, Laravel.Error), error_page : Str }),
].{
	## One variant, so that later operations do not change the type.
	Operation := [Append(Middleware)]

	## The framework middleware that a route can exclude with `Route.without_middleware`.
	BuiltIn : [EncryptCookies, PreventRequestForgery, StartSession]

	## The framework middleware that `Route.middleware` and `Route.group` add to a route.
	## A separate union, because a route can add these and cannot exclude them.
	## `AuthenticateToken` runs the token guard and needs no session.
	RouteBuiltIn : [Authenticate, AuthenticateToken, RedirectIfAuthenticated]

	## Whether the tag reads the session guard, so the route needs the session of the web group.
	needs_session : RouteBuiltIn -> Bool
	needs_session = |built_in| built_in != AuthenticateToken

	## The name that the host maps to the framework type.
	route_built_in_name : RouteBuiltIn -> Str
	route_built_in_name = |built_in| match built_in {
		Authenticate => "Authenticate"
		AuthenticateToken => "AuthenticateToken"
		RedirectIfAuthenticated => "RedirectIfAuthenticated"
	}

	## The name that the host maps to the framework type.
	built_in_name : BuiltIn -> Str
	built_in_name = |built_in| match built_in {
		EncryptCookies => "EncryptCookies"
		PreventRequestForgery => "PreventRequestForgery"
		StartSession => "StartSession"
	}

	new : (Request, Next => Try(Response, Laravel.Error)) -> Middleware
	new = |handle!| App(handle!)

	append : Middleware -> Operation
	append = |middleware| Append(middleware)

	## `kind` is `app` or `inertia`. `error_page` is empty when the framework error views render errors.
	describe : List(Operation) -> List({ kind : Str, error_page : Str })
	describe = |operations| operations.map(|Append(middleware)| match middleware {
		App(_) => { kind: "app", error_page: "" }
		Share(options) => { kind: "inertia", error_page: options.error_page }
	})

	run_for_host! : List(Operation), U64, Request => Reply
	run_for_host! = |operations, index, request| match operations.get(index) {
		Ok(Append(App(handle!))) => match handle!(request, Next.{}) {
			Ok(response) => Reply.from_response(response)
			Err(error) => Reply.from_error(error)
		}
		Ok(Append(Share(_))) => Reply.no_item("app middleware")
		Err(_) => Reply.no_item("middleware")
	}

	share_for_host! : List(Operation), U64, Request => Reply
	share_for_host! = |operations, index, request| match operations.get(index) {
		Ok(Append(Share(options))) => match (options.share!)(request) {
			Ok(props) => Reply.shared(props)
			Err(error) => Reply.from_error(error)
		}
		Ok(Append(App(_))) => Reply.no_item("Inertia middleware")
		Err(_) => Reply.no_item("middleware")
	}
}
