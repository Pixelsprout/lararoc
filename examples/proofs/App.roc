app [application] { pf: platform "../../platform/main.roc" }

import pf.Application
import database/Notes
import database/Seeder
import database/Users
import routes/Api
import routes/Web
import tests/Tests

application : Application
application = Application.{
	routing: Application.Routing.{
		web: Web.routes,
		api: Api.routes,
	},
	migrations: [Users.migration, Notes.migration],
	seeder: Seeder.run!,
	tests: Tests.all,
}
