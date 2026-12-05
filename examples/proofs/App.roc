app [application] { pf: platform "../../platform/main.roc" }

import pf.Application
import pf.Middleware as PfMiddleware
import http/Middleware
import routes/Api
import routes/Web
import tests/Tests

application : Application
application = Application.{
	routing: Application.Routing.{
		web: Web.routes,
		api: Api.routes,
	},
	middleware: Application.Groups.{
		web: [PfMiddleware.append(Middleware.inertia), PfMiddleware.append(Middleware.pass)],
	},
	tests: Tests.all,
}
