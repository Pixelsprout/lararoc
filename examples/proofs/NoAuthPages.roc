app [application] { pf: platform "../../platform/main.roc" }

import pf.Application
import pf.Auth
import pf.Response
import pf.Route
import pf.Test
import database/Users
import models/User

## Route middleware in an app with no route named `login`, `dashboard`, or `home`.
application : Application
application = Application.{
	routing: Application.Routing.{
		web: [
			Route.get("/secret", |_request| Ok(Response.json({}))).middleware(Authenticate),
			Route.get("/guests", |_request| Ok(Response.json({}))).middleware(RedirectIfAuthenticated),
		],
	},
	auth: Auth.session(User.auth),
	migrations: [Users.migration],
	tests: [
		Test.new("with no login route, Authenticate gives a guest 401", |{}| {
			_ = Test.get!("/secret").assert_status!(401)
			Ok({})
		}),
		Test.new("with no home route, RedirectIfAuthenticated sends a user to /", |{}| {
			user = User.factory().create!()?
			_ = Test.request("/guests").acting_as(user).send!().assert_redirect_to!("/")
			Ok({})
		}),
	],
}
