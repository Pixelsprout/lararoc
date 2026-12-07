import pf.Hash
import pf.Laravel
import pf.Test
import ../models/User as User

ResponseAssertions := [].{
	assert_invalid_reads_the_session_errors : Test
	assert_invalid_reads_the_session_errors = Test.new("assert_invalid! passes for a form post that fails Required on title", |{}| {
		_ = Test.post("/notes").form({ title: "", body: "Milk" }).send!()
			.assert_invalid!(["title"])
		Ok({})
	})

	assert_invalid_reads_the_json_errors : Test
	assert_invalid_reads_the_json_errors = Test.new("assert_invalid! passes for a JSON post that gets 422", |{}| {
		_ = Test.post("/notes").json({ title: "" }).send!()
			.assert_status!(422)
			.assert_invalid!(["title"])
		Ok({})
	})

	assert_session_has_input_reads_the_old_input : Test
	assert_session_has_input_reads_the_old_input = Test.new("assert_session_has_input! passes for the old input of a failed post", |{}| {
		_ = Test.post("/notes").form({ title: "", body: "Milk" }).send!()
			.assert_session_has_input!("body", "Milk")
		Ok({})
	})

	a_login_is_authenticated_and_a_logout_is_a_guest : Test
	a_login_is_authenticated_and_a_logout_is_a_guest = Test.new("a real login passes assert_authenticated! and its logout passes assert_guest!", |{}| {
		_ = ann!()?
		logged_in = Test.post("/login").form({ email: "ann@example.com", password: "secret-pass" }).send!()
			.assert_authenticated!()
		_ = Test.post("/logout").with_cookies_from(logged_in).send!()
			.assert_guest!()
		Ok({})
	})
}

ann! : () => Try(User, Laravel.Error)
ann! = || User.create!({ name: "Ann", email: "ann@example.com", email_verified_at: Null, password: Hash.make!("secret-pass")? })
