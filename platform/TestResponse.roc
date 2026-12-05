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

	assert_inertia! : TestResponse, (Page -> Page) => TestResponse
	assert_inertia! = |response, describe| {
		page = describe(Page.{ components: [] })
		if page.components.is_empty() {
			HostTest.assert!(response.id, InertiaPage)
		} else {
			for component in page.components {
				HostTest.assert!(response.id, InertiaComponent(component))
			}
		}
		response
	}

	## A pure chain of page checks. The host runs each check on the Inertia page.
	Page := { components : List(Str) }.{
		component : Page, Str -> Page
		component = |page, name| Page.{ components: page.components.append(name) }
	}
}
