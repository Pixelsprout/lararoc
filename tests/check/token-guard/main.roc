app [application] { pf: platform "../../../platform/main.roc" }

import pf.Application
import pf.Response
import pf.Route

application : Application
application = Application.{
	routing: Application.Routing.{
		api: [
			Route.get("/notes", |_request| Ok(Response.json({}))).middleware(AuthenticateToken),
			Route.get("/me", |_request| Ok(Response.json({}))).middleware(Authenticate),
		],
	},
}
