app [application] { pf: platform "../../platform/main.roc" }

import pf.Application
import pf.Auth
import pf.Event
import database/ApiTokens
import database/Notes
import pf.Schedule
import console/Commands
import database/Seeder
import database/Users
import listeners/Writers
import models/ApiToken
import models/User
import pf.Middleware as PfMiddleware
import http/Middleware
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
	auth: Auth.session(User.auth).token(ApiToken.user!),
	migrations: [Users.migration, Notes.migration, ApiTokens.migration],
	seeder: Seeder.run!,
	middleware: Application.Groups.{
		web: [PfMiddleware.append(Middleware.inertia), PfMiddleware.append(Middleware.pass), PfMiddleware.append(Middleware.stamp)],
	},
	commands: Commands.all,
	schedule: [Schedule.command("proofs:write").every_minute()],
	tests: Tests.all,
}
