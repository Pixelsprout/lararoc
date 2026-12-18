## Hosted effects. An app imports the subsystem modules, not this one.
HostTest := [].{

	## Sends a GET request through the application of the running test. Returns a response handle.
	get! : Str => U64

	## Sends a request from JSON text: `{ path, method, headers: [{ name, value }], cookies_from: [id], body_kind, body, from: [page], follow_redirects, acting_as: [id] }`. `body_kind` is "", "bytes" (a separate list), "raw", "form", or "json".
	send! : Str, List(U8) => U64

	assert! : U64, Assertion => {}

	## Checks a table of the test database. `Has` and `Missing` hold the columns as JSON text.
	assert_database! : Str, DatabaseAssertion => {}

	## Counts each query of the running test from now on. The host checks the count at the end of the test.
	expects_database_query_count! : U64 => {}

	## Moves the clock of the application of the running test forward, and stops it there.
	travel! : U64 => {}

	DatabaseAssertion := [
		Has(Str),
		Missing(Str),
		Count(U64),
	]

	## A check of `TestResponse`. `Json` and each `value` hold JSON text.
	Assertion := [
		Ok,
		Bytes(List(U8)),
		Json(Str),
		InertiaPage,
		InertiaComponent(Str),
		InertiaHasCount({ path : Str, count : U64 }),
		InertiaEquals({ path : Str, value : Str }),
		InertiaFlash({ path : Str, value : Str }),
		Status(U16),
		See(Str),
		DontSee(Str),
		Header({ name : Str, value : Str }),
		RedirectTo(Str),
		Invalid(List(Str)),
		SessionHasInput({ key : Str, value : Str }),
		SessionMissingInput(Str),
		Authenticated,
		Guest,
	]
}
