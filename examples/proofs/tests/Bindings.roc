import pf.Test
import ../models/Note as Note

Bindings := [].{
	the_route_parameter_finds_the_model : Test
	the_route_parameter_finds_the_model = Test.new(
		"the route parameter finds the model",
		|{}| {
			_ = Note.create!({ title: "first", author: "ann" })?
			_ = Note.create!({ title: "second", author: "bob" })?
			_ = Test.get!("/notes/2").assert_ok!().assert_json!({ title: "second" })
			Ok({})
		},
	)

	a_key_that_is_not_an_integer_gives_404 : Test
	a_key_that_is_not_an_integer_gives_404 = Test.new(
		"a key that is not an integer gives 404",
		|{}| {
			_ = Test.get!("/notes/abc").assert_status!(404)
			Ok({})
		},
	)

	a_key_with_no_row_gives_404 : Test
	a_key_with_no_row_gives_404 = Test.new(
		"a key with no row gives 404",
		|{}| {
			_ = Note.create!({ title: "first", author: "ann" })?
			_ = Test.get!("/notes/999999").assert_status!(404)
			Ok({})
		},
	)

	a_route_without_the_parameter_is_a_framework_failure : Test
	a_route_without_the_parameter_is_a_framework_failure = Test.new(
		"a route without the parameter is a framework failure",
		|{}| {
			_ = Note.create!({ title: "first", author: "ann" })?
			_ = Test.get!("/things/1")
				.assert_status!(500)
				.assert_see!("can't find a model: the route has no `note` parameter")
			Ok({})
		},
	).with_env("APP_DEBUG", "true")

	each_request_finds_its_model_once : Test
	each_request_finds_its_model_once = Test.new(
		"each request finds its model once",
		|{}| {
			note = Note.create!({ title: "first", author: "ann" })?
			Test.expects_database_query_count!(2)
			path = "/bound/twice/${note.id.to_str()}"
			_ = Test.get!(path).assert_ok!().assert_json!({ first: "first", second: "first" })
			_ = Test.get!(path).assert_ok!()
			Ok({})
		},
	)

	a_model_call_after_a_write_finds_the_new_row : Test
	a_model_call_after_a_write_finds_the_new_row = Test.new(
		"a model! call after a write finds the new row",
		|{}| {
			note = Note.create!({ title: "first", author: "ann" })?
			_ = Test.request("/bound/write/${note.id.to_str()}").method("PUT").send!()
				.assert_ok!()
				.assert_json!({ before: "first", after: "changed" })
			Ok({})
		},
	)

	a_model_call_after_a_rollback_finds_the_old_row : Test
	a_model_call_after_a_rollback_finds_the_old_row = Test.new(
		"a model! call after a rollback finds the old row",
		|{}| {
			note = Note.create!({ title: "first", author: "ann" })?
			_ = Test.request("/bound/rollback/${note.id.to_str()}").method("PUT").send!()
				.assert_ok!()
				.assert_json!({ after: "first" })
			Ok({})
		},
	)
}
