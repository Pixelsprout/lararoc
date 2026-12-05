app [application] { pf: platform "../../platform/main.roc" }

import pf.Application
import config/Cors
import config/Database
import config/Services
import database/migrations/Migrations
import routes/Web
import routes/Api
import tests/Tests

application : Application
application = Application.{
	routing: Application.Routing.{
		web: Web.routes,
		api: Api.routes,
	},
	config: Application.Sections.{
		cors: Cors.cors,
		database: Database.database,
	},
	migrations: Migrations.all,
	tests: Tests.all,
}
