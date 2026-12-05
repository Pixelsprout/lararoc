app [application] { pf: platform "../../platform/main.roc" }

import pf.Application
import database/Seeder
import database/Users
import routes/Api
import tests/Tests

application : Application
application = Application.{
	routing: Application.Routing.{
		api: Api.routes,
	},
	migrations: [Users.migration],
	seeder: Seeder.run!,
	tests: Tests.all,
}
