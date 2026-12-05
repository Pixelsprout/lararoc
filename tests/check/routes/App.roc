app [application] { pf: platform "../../../platform/main.roc" }

import pf.Application
import pf.Laravel
import pf.Response
import pf.Route

application : Application
application = Application.{
	routing: Application.Routing.{
		web: [
			Route.get("/users", |_request| Ok(Response.json({}))).name("users.index"),
			Route.fallback(|_request| Laravel.abort(404)).name("missing"),
		],
		api: [
			Route.get("/users", |_request| Ok(Response.json({}))).name("users.index"),
		],
	},
}
