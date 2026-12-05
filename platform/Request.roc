Request := { method : Str, path : Str }.{
	method : Request -> Str
	method = |request| request.method

	path : Request -> Str
	path = |request| request.path
}
