import pf.Nullable
import pf.Test

Requests := [].{
	put_and_delete_reach_their_routes : Test
	put_and_delete_reach_their_routes = Test.new("Test.post, Test.put, and Test.delete reach the routes of their methods", |{}| {
		_ = Test.post("/items").send!().assert_see!("POST -")
		_ = Test.put("/items/3").send!().assert_see!("PUT 3")
		_ = Test.delete("/items/5").send!().assert_see!("DELETE 5")
		Ok({})
	})

	a_form_reaches_the_handler : Test
	a_form_reaches_the_handler = Test.new("a form record reaches a handler that reads title", |{}| {
		_ = Test.post("/notes").form({ title: "Hello" }).send!().assert_ok!().assert_json!({ title: "Hello", body: none })
		Ok({})
	})

	a_json_record_with_an_empty_title_gets_422 : Test
	a_json_record_with_an_empty_title_gets_422 = Test.new("a JSON record with an empty title gets 422 JSON", |{}| {
		_ = Test.post("/notes").json({ title: "" }).send!()
			.assert_status!(422)
			.assert_json!({ errors: { title: ["The title field is required."] } })
		Ok({})
	})

	the_last_body_wins : Test
	the_last_body_wins = Test.new("the last body, form, or json call sets the body", |{}| {
		_ = Test.post("/notes").json({ title: "" }).form({ title: "Form" }).send!().assert_ok!().assert_json!({ title: "Form" })
		_ = Test.post("/echo").form({ name: "Form" }).body("name=Raw").header("content-type", "application/x-www-form-urlencoded").send!()
			.assert_json!({ name: "Raw" })
		Ok({})
	})

	from_sets_the_page_that_a_redirect_goes_back_to : Test
	from_sets_the_page_that_a_redirect_goes_back_to = Test.new("from sets the page that a failed validation redirects back to", |{}| {
		_ = Test.post("/notes").from("/a").form({ title: "" }).send!().assert_redirect_to!("/a")
		Ok({})
	})

	follow_redirects_returns_the_final_get : Test
	follow_redirects_returns_the_final_get = Test.new("follow_redirects returns the response of the final GET", |{}| {
		_ = Test.request("/go").follow_redirects().send!().assert_ok!().assert_json!({ id: "8" })
		_ = Test.post("/items/redirect").follow_redirects().send!().assert_ok!().assert_see!("GET -")
		Ok({})
	})
}

none : Nullable(Str)
none = Null
