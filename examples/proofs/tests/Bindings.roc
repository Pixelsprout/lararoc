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
}
