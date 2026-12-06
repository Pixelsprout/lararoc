import Response

Redirect := [].{
	to : Str -> Response
	to = |path| Response.redirect_to(path)

	## The host builds the URL when it converts the response. An unknown name or a missing
	## parameter then fails the request as a framework error.
	route : Str, params -> Response where [params.Json.Encodable([])]
	route = |name, params| Response.redirect_route(name, Json.to_str(params))

	## The page that `Authenticate` kept when it sent a guest to log in, else the named route.
	## `params` are as `route` takes them.
	intended : Str, params -> Response where [params.Json.Encodable([])]
	intended = |name, params| Response.redirect_intended(name, Json.to_str(params))
}
