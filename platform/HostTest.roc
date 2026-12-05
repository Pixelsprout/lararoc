## Hosted effects. An app imports the subsystem modules, not this one.
HostTest := [].{

	## Sends a GET request through the application of the running test. Returns a response handle.
	get! : Str => U64

	## Sends a GET request from JSON text: `{ path, headers: [{ name, value }], cookies_from: [id] }`.
	send! : Str => U64

	## kind: 0 ok, 1 json (value = JSON text), 2 inertia page, 3 inertia component (value = name),
	## 4 status (value = the code), 5 see (value = text), 6 dont see (value = text),
	## 7 header (value = name, a newline, value), 8 redirect (value = target)
	assert! : U64, U8, Str => {}
}
