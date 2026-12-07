app [application] { pf: platform "../../platform/main.roc" }

import pf.Application
import pf.Auth
import pf.Middleware
import database/Seeder
import database/migrations/Migrations
import http/middleware/HandleInertiaRequests
import models/User
import routes/Web
import tests/Tests

application : Application
application = Application.{
	routing: Application.Routing.{
		web: Web.routes,
	},
	middleware: Application.Groups.{
		web: [Middleware.append(HandleInertiaRequests.middleware)],
	},
	auth: Auth.session(User.auth),
	migrations: Migrations.all,
	seeder: Seeder.run!,
	tests: Tests.all,
}
