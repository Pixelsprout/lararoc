app [application] { pf: platform "../../platform/main.roc" }

import pf.Application
import pf.Event
import database/Seeder
import database/Users
import listeners/Writers
import routes/Api
import tests/Tests

application : Application
application = Application.{
	routing: Application.Routing.{
		api: Api.routes,
	},
	events: [
		Event.listen(Writers.first!),
		Event.listen(Writers.refuse!),
		Event.listen(Writers.second!),
		Event.listen(Writers.after_refusal!),
	],
	migrations: [Users.migration],
	seeder: Seeder.run!,
	tests: Tests.all,
}
