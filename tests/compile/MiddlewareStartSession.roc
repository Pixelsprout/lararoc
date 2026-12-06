app [application] { pf: platform "../../platform/main.roc" }

import pf.Application
import pf.Response
import pf.Route

## `Route.middleware` takes only `Middleware.RouteBuiltIn`, so a route cannot add a group middleware twice.
application : Application
application = Application.{
	routing: Application.Routing.{
		web: [Route.get("/", |_request| Ok(Response.json({}))).middleware(StartSession)],
	},
}
