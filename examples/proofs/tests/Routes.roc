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

	each_method_registers_its_route : Test
	each_method_registers_its_route = Test.new(
		"post put patch delete and any register their routes",
		|{}| {
			_ = Test.request("/items").method("POST").send!().assert_status!(200).assert_see!("POST -")
			_ = Test.request("/items/3").method("PUT").send!().assert_see!("PUT 3")
			_ = Test.request("/items/4").method("PATCH").send!().assert_see!("PATCH 4")
			_ = Test.request("/items/5").method("DELETE").send!().assert_see!("DELETE 5")
			_ = Test.request("/anything").method("PATCH").send!().assert_see!("PATCH -")
			_ = Test.get!("/anything").assert_see!("GET -")
			_ = Test.get!("/items").assert_status!(405)
			Ok({})
		},
	)

	the_forgery_check_refuses_a_cross_site_post : Test
	the_forgery_check_refuses_a_cross_site_post = Test.new(
		"the forgery check refuses a cross site post",
		|{}| {
			_ = Test.request("/guarded").method("POST").header("sec-fetch-site", "cross-site").send!()
				.assert_status!(403)
				.assert_header!("X-CSRF-Error", "token-mismatch")
			Ok({})
		},
	)

	without_middleware_skips_the_forgery_check : Test
	without_middleware_skips_the_forgery_check = Test.new(
		"without middleware skips the forgery check",
		|{}| {
			_ = Test.request("/open").method("POST").header("sec-fetch-site", "cross-site").send!()
				.assert_status!(200)
				.assert_see!("POST -")
			Ok({})
		},
	)

	a_middleware_changes_the_downstream_response : Test
	a_middleware_changes_the_downstream_response = Test.new(
		"a middleware changes the status and headers of the downstream response",
		|{}| {
			_ = Test.get!("/stamped")
				.assert_status!(203)
				.assert_header!("X-Stamp", "yes")
				.assert_json!({ from: "handler" })
			Ok({})
		},
	)

	a_middleware_reads_the_downstream_headers : Test
	a_middleware_reads_the_downstream_headers = Test.new(
		"a middleware reads and replaces the headers of the downstream response",
		|{}| {
			_ = Test.get!("/peek")
				.assert_ok!()
				.assert_header!("X-Seen", "handler")
				.assert_header!("X-From-Handler", "handler")
				.assert_header!("X-Replaced", "by the middleware")
			Ok({})
		},
	)
}
