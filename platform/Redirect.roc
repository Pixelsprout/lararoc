import Response

Redirect := [].{
	to : Str -> Response
	to = |path| Response.redirect_to(path)

	## The host builds the URL when it converts the response. An unknown name or a missing
	## parameter then fails the request as a framework error.
	route : Str, params -> Response where [params.Json.Encodable([])]
	route = |name, params| Response.redirect_route(name, Json.to_str(params))
}
