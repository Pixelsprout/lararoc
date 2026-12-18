import HostTest

## A handle to a response that the host keeps until the test ends. Each assertion
## records a failure in the host and returns the response, so the chain continues.
TestResponse := { id : U64 }.{
	from_host : U64 -> TestResponse
	from_host = |handle| TestResponse.{ id: handle }

	id : TestResponse -> U64
	id = |response| response.id

	assert_ok! : TestResponse => TestResponse
	assert_ok! = |response| {
		HostTest.assert!(response.id, Ok)
		response
	}

	assert_bytes! : TestResponse, List(U8) => TestResponse
	assert_bytes! = |response, data| {
		HostTest.assert!(response.id, Bytes(data))
		response
	}

	assert_status! : TestResponse, U16 => TestResponse
	assert_status! = |response, status| {
		HostTest.assert!(response.id, Status(status))
		response
	}

	assert_header! : TestResponse, Str, Str => TestResponse
	assert_header! = |response, name, value| {
		HostTest.assert!(response.id, Header({ name, value }))
		response
	}

	## A path resolves against the origin of the request.
	assert_redirect_to! : TestResponse, Str => TestResponse
	assert_redirect_to! = |response, target| {
		HostTest.assert!(response.id, RedirectTo(target))
		response
	}

	## The response JSON must contain the record, as `assert_json` of the framework checks.
	assert_json! : TestResponse, a => TestResponse where [a.Json.Encodable([])]
	assert_json! = |response, expected| {
		HostTest.assert!(response.id, Json(Json.to_str(expected)))
		response
	}

	## The body must contain the text.
	assert_see! : TestResponse, Str => TestResponse
	assert_see! = |response, text| {
		HostTest.assert!(response.id, See(text))
		response
	}

	assert_dont_see! : TestResponse, Str => TestResponse
	assert_dont_see! = |response, text| {
		HostTest.assert!(response.id, DontSee(text))
		response
	}

	## Each field must have a validation error, in the session `errors` or the JSON `errors` of a 422.
	## An empty list passes when any field has one.
	assert_invalid! : TestResponse, List(Str) => TestResponse
	assert_invalid! = |response, fields| {
		HostTest.assert!(response.id, Invalid(fields))
		response
	}

	## The response must flash this old input, by dot-notation key.
	assert_session_has_input! : TestResponse, Str, a => TestResponse where [a.Json.Encodable([])]
	assert_session_has_input! = |response, key, value| {
		HostTest.assert!(response.id, SessionHasInput({ key, value: Json.to_str(value) }))
		response
	}

	## The response must flash no old input at this dot-notation key, as for a password field.
	assert_session_missing_input! : TestResponse, Str => TestResponse
	assert_session_missing_input! = |response, key| {
		HostTest.assert!(response.id, SessionMissingInput(key))
		response
	}

	## The session must hold a logged-in user after the request. A request sent `acting_as` a
	## user does not pass, because `acting_as` writes no session.
	assert_authenticated! : TestResponse => TestResponse
	assert_authenticated! = |response| {
		HostTest.assert!(response.id, Authenticated)
		response
	}

	## The session must hold no logged-in user after the request.
	assert_guest! : TestResponse => TestResponse
	assert_guest! = |response| {
		HostTest.assert!(response.id, Guest)
		response
	}

	assert_inertia! : TestResponse, (Page -> Page) => TestResponse
	assert_inertia! = |response, describe| {
		page = describe(Page.{ checks: [] })
		if page.checks.is_empty() {
			HostTest.assert!(response.id, InertiaPage)
		} else {
			for check in page.checks {
				HostTest.assert!(response.id, check)
			}
		}
		response
	}

	## A pure chain of page checks. The host runs each check on the Inertia page, and each
	## failed check records its own failure. A path is dotted, such as `notes.data.0.id`.
	Page := { checks : List(HostTest.Assertion) }.{
		component : Page, Str -> Page
		component = |page, name| Page.{ checks: page.checks.append(InertiaComponent(name)) }

		## The prop must be a list or a record with `count` items.
		has_count : Page, Str, U64 -> Page
		has_count = |page, path, count| Page.{ checks: page.checks.append(InertiaHasCount({ path, count })) }

		## Records match in any field order.
		equals : Page, Str, a -> Page where [a.Json.Encodable([])]
		equals = |page, path, value| Page.{ checks: page.checks.append(InertiaEquals({ path, value: Json.to_str(value) })) }

		## Reads the page `flash` field, not the props.
		flash : Page, Str, a -> Page where [a.Json.Encodable([])]
		flash = |page, path, value| Page.{ checks: page.checks.append(InertiaFlash({ path, value: Json.to_str(value) })) }
	}
}
