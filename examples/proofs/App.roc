app [application] { pf: platform "../../platform/main.roc" }

import pf.Application
import pf.Middleware as PfMiddleware
import database/Seeder
import database/Users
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
	migrations: [Users.migration],
	seeder: Seeder.run!,
	middleware: Application.Groups.{
		web: [PfMiddleware.append(Middleware.inertia), PfMiddleware.append(Middleware.pass)],
	},
	tests: Tests.all,
}
