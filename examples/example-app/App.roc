app [application] { pf: platform "../../platform/main.roc" }

import pf.Application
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
	migrations: Migrations.all,
	tests: Tests.all,
}
