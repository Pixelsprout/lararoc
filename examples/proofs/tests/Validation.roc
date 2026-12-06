import pf.Hash
import pf.Nullable
import pf.Test
import pf.TestResponse
import ../models/User as User

Validation := [].{
	an_empty_title_redirects_back : Test
	an_empty_title_redirects_back = Test.new("an empty title redirects back with an error on title and the old input", |{}| {
		page = visit!("/notes/create")
		back = post_form!(page, "/notes", "title=&body=Some+text").assert_redirect_to!("/notes/create")
		_ = Test.request("/form/state").with_cookies_from(back).send!()
			.assert_json!({ title_errors: ["The title field is required."], old_body: "Some text" })
		Ok({})
	})

	a_long_title_fails_on_title : Test
	a_long_title_fails_on_title = Test.new("a title of 256 characters fails on title", |{}| {
		page = visit!("/notes/create")
		back = post_form!(page, "/notes", "title=${Str.repeat("a", 256)}").assert_redirect_to!("/notes/create")
		_ = Test.request("/form/state").with_cookies_from(back).send!()
			.assert_json!({ title_errors: ["The title field must not be greater than 255 characters."] })
		Ok({})
	})

	the_next_inertia_page_has_the_errors_prop : Test
	the_next_inertia_page_has_the_errors_prop = Test.new("after the redirect the Inertia errors prop holds the first message", |{}| {
		page = visit!("/notes/create")
		back = post_form!(page, "/notes", "title=").assert_redirect_to!("/notes/create")
		_ = Test.request("/notes/create").header("X-Inertia", "true").with_cookies_from(back).send!()
			.assert_ok!()
			.assert_json!({ component: "Notes/Create", props: { errors: { title: "The title field is required." } } })
		Ok({})
	})

	a_json_request_gets_422 : Test
	a_json_request_gets_422 = Test.new("a JSON request gets 422 with the message and the errors", |{}| {
		_ = post_json!("/notes", "{\"title\":\"\"}")
			.assert_status!(422)
			.assert_json!({ message: "The title field is required.", errors: { title: ["The title field is required."] } })
		Ok({})
	})

	a_taken_email_fails_unique : Test
	a_taken_email_fails_unique = Test.new("register with an email that exists fails Unique", |{}| {
		_ = User.create!({ name: "Ann", email: "ann@example.com", email_verified_at: Null, password: Hash.make!("password")? })?
		_ = post_json!("/register", "{\"name\":\"Ann\",\"email\":\"ann@example.com\",\"password\":\"password\",\"password_confirmation\":\"password\"}")
			.assert_status!(422)
			.assert_json!({ errors: { email: ["The email has already been taken."] } })
		_ = post_json!("/register", "{\"name\":\"Bob\",\"email\":\"bob@example.com\",\"password\":\"password\",\"password_confirmation\":\"password\"}")
			.assert_ok!()
			.assert_json!({ name: "Bob", email: "bob@example.com" })
		Ok({})
	})

	a_password_without_its_confirmation_fails : Test
	a_password_without_its_confirmation_fails = Test.new("register without a matching password_confirmation fails Confirmed and flashes no password", |{}| {
		page = visit!("/notes/create")
		back = post_form!(page, "/register", "name=Cy&email=cy%40example.com&password=password&password_confirmation=other")
			.assert_redirect_to!("/notes/create")
		_ = Test.request("/form/state").with_cookies_from(back).send!()
			.assert_json!({ password_errors: ["The password field confirmation does not match."], old_email: "cy@example.com", old_password: none })
		Ok({})
	})

	an_empty_nullable_field_reads_as_null : Test
	an_empty_nullable_field_reads_as_null = Test.new("an empty or absent Nullable field reads as Null", |{}| {
		page = visit!("/notes/create")
		_ = post_form!(page, "/notes", "title=Hi&body=").assert_ok!().assert_json!({ title: "Hi", body: none })
		_ = post_form!(page, "/notes", "title=Hi").assert_ok!().assert_json!({ title: "Hi", body: none })
		_ = post_form!(page, "/notes", "title=Hi&body=Text").assert_ok!().assert_json!({ title: "Hi", body: "Text" })
		Ok({})
	})

	a_form_field_with_no_rule_is_a_framework_failure : Test
	a_form_field_with_no_rule_is_a_framework_failure = Test.new("a form field with no rule fails with a message that names the field", |{}| {
		_ = post_json!("/notes/unruled", "{\"title\":\"Hi\",\"extra\":\"x\"}")
			.assert_status!(500)
			.assert_see!("the form field `extra` has no rule")
		Ok({})
	})

	a_form_reads_integer_and_bool_fields : Test
	a_form_reads_integer_and_bool_fields = Test.new("a form reads integer, Dec, and Bool fields from text and from JSON", |{}| {
		page = visit!("/notes/create")
		_ = post_form!(page, "/numbers", "count=7&price=2.5&done=1").assert_ok!().assert_json!({ count: 7.I64, price: 2.5.Dec, done: Bool.True })
		_ = post_json!("/numbers", "{\"count\":7,\"price\":2.5,\"done\":false}").assert_ok!().assert_json!({ count: 7.I64, price: 2.5.Dec, done: Bool.False })
		Ok({})
	})
}

post_form! : TestResponse, Str, Str => TestResponse
post_form! = |previous, path, body|
	Test.request(path).method("POST").header("content-type", "application/x-www-form-urlencoded").with_cookies_from(previous).body(body).send!()

post_json! : Str, Str => TestResponse
post_json! = |path, body|
	Test.request(path).method("POST").header("content-type", "application/json").header("accept", "application/json").body(body).send!()

## An Inertia visit, because the proofs app has no root view for a full page.
visit! : Str => TestResponse
visit! = |path| Test.request(path).header("X-Inertia", "true").send!().assert_ok!()

none : Nullable(Str)
none = Null
