app [application] { pf: platform "../../platform/main.roc" }

import pf.Application
import pf.Auth
import pf.Middleware
import database/CacheTables
import database/Notes
import database/Seeder
import database/Users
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
	migrations: [Users.migration, CacheTables.migration, Notes.migration],
	seeder: Seeder.run!,
	tests: Tests.all,
}
