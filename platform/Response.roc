Response := [
	JsonBody({ status : U16, body : Str }),
	InertiaPage({ component : Str, props : Str }),
	## The response of `next.run!`. The host holds it, so Roc sees only the status.
	Downstream({ status : U16 }),
].{
	json : a -> Response where [a.Json.Encodable([])]
	json = |value| JsonBody({ status: 200, body: Json.to_str(value) })
}
