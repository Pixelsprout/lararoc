app [application] { pf: platform "../../platform/main.roc" }

import pf.Application
import pf.Middleware
import config/Cors
import config/Database
import config/Services
import database/migrations/Migrations
import database/seeders/DatabaseSeeder
import routes/Web
import routes/Api
import http/middleware/HandleInertiaRequests
import http/middleware/ExampleMiddleware
import tests/Tests

application : Application
application = Application.{
	routing: Application.Routing.{
		web: Web.routes,
		api: Api.routes,
	},
	middleware: Application.Groups.{
		web: [
			Middleware.append(HandleInertiaRequests.middleware),
			Middleware.append(ExampleMiddleware.middleware),
		],
	},
	config: Application.Sections.{
		cors: Cors.cors,
		database: Database.database,
	},
	migrations: Migrations.all,
	seeder: DatabaseSeeder.run!,
	tests: Tests.all,
}
