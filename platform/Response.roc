Response := [
	JsonBody({ status : U16, body : Str }),
	InertiaPage({ component : Str, props : Str }),
].{
	json : a -> Response where [a.Json.Encodable([])]
	json = |value| JsonBody({ status: 200, body: Json.to_str(value) })
}
