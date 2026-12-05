app [application] { pf: platform "../../platform/main.roc" }

import pf.Application
import pf.Event
import database/Notes
import database/Seeder
import database/Users
import listeners/Writers
import routes/Api
import routes/Web
import tests/Tests

application : Application
application = Application.{
	routing: Application.Routing.{
		web: Web.routes,
		api: Api.routes,
	},
	events: [
		Event.listen(Writers.first!),
		Event.listen(Writers.refuse!),
		Event.listen(Writers.second!),
		Event.listen(Writers.after_refusal!),
	],
	migrations: [Users.migration, Notes.migration],
	seeder: Seeder.run!,
	tests: Tests.all,
}
