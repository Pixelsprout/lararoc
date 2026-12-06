app [application] { pf: platform "../../platform/main.roc" }

import pf.Application
import pf.Response
import pf.Route

## `without_middleware` takes only `Middleware.BuiltIn`, so a route cannot exclude a route middleware.
application : Application
application = Application.{
	routing: Application.Routing.{
		web: [Route.get("/", |_request| Ok(Response.json({}))).without_middleware(Authenticate)],
	},
}
