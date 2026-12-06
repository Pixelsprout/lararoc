app [application] { pf: platform "../../platform/main.roc" }

import pf.Application
import pf.Auth
import pf.Response
import pf.Route
import pf.Test
import database/Users
import models/User

## Requests that the host must refuse. The command `test` must fail each test and name the cause.
application : Application
application = Application.{
	routing: Application.Routing.{
		web: [Route.post("/echo", |_request| Ok(Response.json({})))],
	},
	auth: Auth.session(User.auth),
	migrations: [Users.migration],
	tests: [
		Test.new("acting_as an id with no row", |{}| {
			_ = Test.post("/echo").acting_as({ id: 4242.I64 }).send!().assert_ok!()
			Ok({})
		}),
		Test.new("a form with a nested value", |{}| {
			_ = Test.post("/echo").form({ title: "Hi", tags: ["a", "b"] }).send!().assert_ok!()
			Ok({})
		}),
	],
}
