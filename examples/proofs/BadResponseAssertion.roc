app [application] { pf: platform "../../platform/main.roc" }

import pf.Application
import pf.Auth
import pf.Hash
import pf.Test
import database/Notes
import database/Users
import models/User
import routes/Web

## Response assertions that fail. The command `test` must report each one and fail its test.
application : Application
application = Application.{
	routing: Application.Routing.{ web: Web.routes },
	auth: Auth.session(User.auth),
	migrations: [Users.migration, Notes.migration],
	tests: [
		Test.new("assert_invalid! and assert_session_has_input! on the wrong field", |{}| {
			_ = Test.post("/notes").form({ title: "", body: "Milk" }).send!()
				.assert_invalid!(["body"])
				.assert_session_has_input!("body", "Bread")
				.assert_session_missing_input!("body")
				.assert_invalid!(["title"])
			Ok({})
		}),
		Test.new("assert_invalid! on a valid post", |{}| {
			_ = Test.post("/notes").form({ title: "Hi" }).send!()
				.assert_invalid!([])
				.assert_ok!()
			Ok({})
		}),
		Test.new("assert_authenticated! for a guest and for acting_as", |{}| {
			user = User.create!({ name: "Ann", email: "ann@example.com", email_verified_at: Null, password: Hash.make!("secret-pass")? })?
			_ = Test.post("/login").form({ email: "ann@example.com", password: "wrong-pass" }).send!()
				.assert_authenticated!()
				.assert_guest!()
			_ = Test.request("/auth/user").acting_as(user).send!()
				.assert_authenticated!()
			Ok({})
		}),
		Test.new("assert_guest! after a real login", |{}| {
			_ = User.create!({ name: "Ann", email: "ann@example.com", email_verified_at: Null, password: Hash.make!("secret-pass")? })?
			_ = Test.post("/login").form({ email: "ann@example.com", password: "secret-pass" }).send!()
				.assert_guest!()
				.assert_redirect_to!("/nowhere")
			Ok({})
		}),
	],
}
