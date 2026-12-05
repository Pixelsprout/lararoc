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
}

post! = |path, content_type, body| Test.request(path).method("POST").header("content-type", content_type).body(body).send!()
