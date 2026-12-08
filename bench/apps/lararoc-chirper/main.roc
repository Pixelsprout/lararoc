app [application] { pf: platform "../../../platform/main.roc" }

import pf.Application
import database/Seeder
import database/migrations/Migrations
import routes/Api

application : Application
application = Application.{
	routing: Application.Routing.{
		api: Api.routes,
		health: "/up",
	},
	migrations: Migrations.all,
	seeder: Seeder.run!,
}
