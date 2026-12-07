app [application] { pf: platform "../../platform/main.roc" }

import pf.Application
import pf.Auth
import pf.Event
import pf.Middleware
import pf.Schedule
import config/Cors
import config/Database
import config/Services
import console/Inspire
import database/migrations/Migrations
import database/seeders/DatabaseSeeder
import listeners/Example
import models/User
import routes/Web
import routes/Api
import routes/Channels
import http/middleware/HandleInertiaRequests
import http/middleware/ExampleMiddleware
import tests/Tests

application : Application
application = Application.{
	routing: Application.Routing.{
		web: Web.routes,
		api: Api.routes,
		channels: Channels.routes,
		health: "/up",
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
	auth: Auth.session(User.auth),
	migrations: Migrations.all,
	seeder: DatabaseSeeder.run!,
	commands: [Inspire.command],
	schedule: [Schedule.command("inspire").hourly()],
	events: [Event.listen(Example.handle!)],
	tests: Tests.all,
}
