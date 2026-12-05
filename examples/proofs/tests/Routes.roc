import pf.Test

Routes := [].{
	a_named_route_builds_a_url : Test
	a_named_route_builds_a_url = Test.new(
		"a named route builds a url with a parameter and a query field",
		|{}| {
			_ = Test.get!("/links")
				.assert_ok!()
				.assert_json!({ user: "http://localhost/users/5?page=2", about: "http://localhost/about" })
			Ok({})
		},
	)

	an_unknown_name_is_a_framework_failure : Test
	an_unknown_name_is_a_framework_failure = Test.new(
		"an unknown route name is a framework failure",
		|{}| {
			_ = Test.get!("/links/unknown").assert_json!({ failure: Bool.True })
			Ok({})
		},
	)

	a_missing_parameter_is_a_framework_failure : Test
	a_missing_parameter_is_a_framework_failure = Test.new(
		"a missing route parameter is a framework failure",
		|{}| {
			_ = Test.get!("/links/missing").assert_json!({ failure: Bool.True })
			Ok({})
		},
	)

	redirect_route_returns_a_redirect : Test
	redirect_route_returns_a_redirect = Test.new(
		"redirect route returns a redirect to the named route",
		|{}| {
			_ = Test.get!("/users/7/redirect")
				.assert_status!(302)
				.assert_redirect_to!("/users/7")
			Ok({})
		},
	)

	redirect_to_returns_a_redirect : Test
	redirect_to_returns_a_redirect = Test.new(
		"redirect to returns a redirect to the path",
		|{}| {
			_ = Test.get!("/go").assert_redirect_to!("/users/8")
			Ok({})
		},
	)

	status_and_header_reach_the_response : Test
	status_and_header_reach_the_response = Test.new(
		"status and header reach the response",
		|{}| {
			_ = Test.get!("/users")
				.assert_status!(201)
				.assert_header!("X-Proof", "yes")
				.assert_see!("made")
			Ok({})
		},
	)

	the_request_reads_a_route_parameter : Test
	the_request_reads_a_route_parameter = Test.new(
		"the request reads a route parameter",
		|{}| {
			_ = Test.get!("/users/42").assert_json!({ id: "42" })
			Ok({})
		},
	)

	the_request_reads_input_and_headers : Test
	the_request_reads_input_and_headers = Test.new(
		"the request reads query input and a missing header",
		|{}| {
			_ = Test.get!("/echo?name=Ada%20L").assert_json!({ name: "Ada L", header: "none" })
			Ok({})
		},
	)
}
