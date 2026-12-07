import pf.Test

Input := [].{
	a_form_body_comes_before_the_query : Test
	a_form_body_comes_before_the_query = Test.new(
		"request input reads a form body before the query string",
		|{}| {
			_ = post!("/echo?name=query", "application/x-www-form-urlencoded", "name=Ada+L&other=x")
				.assert_json!({ name: "Ada L" })
			Ok({})
		},
	)

	a_json_body_gives_scalars_as_text : Test
	a_json_body_gives_scalars_as_text = Test.new(
		"request input reads string number and bool values of a json body as text",
		|{}| {
			_ = post!("/echo", "application/json", "{\"name\":\"Grace\"}").assert_json!({ name: "Grace" })
			_ = post!("/echo", "application/json", "{\"name\":7}").assert_json!({ name: "7" })
			_ = post!("/echo", "application/json", "{\"name\":true}").assert_json!({ name: "true" })
			Ok({})
		},
	)

	the_query_answers_what_the_body_lacks : Test
	the_query_answers_what_the_body_lacks = Test.new(
		"request input falls back to the query string",
		|{}| {
			_ = post!("/echo?name=query", "application/json", "{\"other\":\"x\",\"name\":{\"nested\":1}}").assert_json!({ name: "query" })
			_ = post!("/echo?name=query", "text/plain", "name=body").assert_json!({ name: "query" })
			Ok({})
		},
	)

	a_form_field_is_trimmed : Test
	a_form_field_is_trimmed = Test.new(
		"request input trims a form field",
		|{}| {
			_ = post!("/echo", "application/x-www-form-urlencoded", "name=+Milk+").assert_json!({ name: "Milk" })
			Ok({})
		},
	)

	an_empty_form_field_is_missing : Test
	an_empty_form_field_is_missing = Test.new(
		"request input reads an empty form field as missing",
		|{}| {
			_ = post!("/echo", "application/x-www-form-urlencoded", "name=").assert_json!({ name: "none" })
			_ = post!("/echo", "application/x-www-form-urlencoded", "name=+++").assert_json!({ name: "none" })
			Ok({})
		},
	)

	a_json_field_is_trimmed : Test
	a_json_field_is_trimmed = Test.new(
		"request input trims a json string field",
		|{}| {
			_ = post!("/echo", "application/json", "{\"name\":\" x \"}").assert_json!({ name: "x" })
			Ok({})
		},
	)

	a_password_keeps_its_spaces : Test
	a_password_keeps_its_spaces = Test.new(
		"request input keeps the spaces of a password field",
		|{}| {
			_ = post!("/echo", "application/x-www-form-urlencoded", "password=+secret+").assert_json!({ password: " secret " })
			_ = Test.get!("/echo?password=+secret+").assert_json!({ password: " secret " })
			Ok({})
		},
	)

	a_query_value_is_trimmed : Test
	a_query_value_is_trimmed = Test.new(
		"request input trims a query value and reads an empty one as missing",
		|{}| {
			_ = Test.get!("/echo?name=+Ada+").assert_json!({ name: "Ada" })
			_ = Test.get!("/echo?name=").assert_json!({ name: "none" })
			Ok({})
		},
	)

	a_body_over_the_limit_is_413 : Test
	a_body_over_the_limit_is_413 = Test.new(
		"a body larger than the 2 MB body limit gives 413",
		|{}| {
			_ = post!("/echo", "application/x-www-form-urlencoded", "name=${Str.repeat("a", 2 * 1024 * 1024)}").assert_status!(413)
			Ok({})
		},
	)

	a_malformed_json_body_is_400 : Test
	a_malformed_json_body_is_400 = Test.new(
		"a json body that does not parse gives 400",
		|{}| {
			_ = post!("/echo", "application/json", "{\"name\":").assert_status!(400)
			Ok({})
		},
	)
}

post! =|path, content_type, body| Test.request(path).method("POST").header("content-type", content_type).body(body).send!()
