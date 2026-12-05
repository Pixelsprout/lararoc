app [application] { pf: platform "../../platform/main.roc" }

import pf.Application
import database/Seeder
import database/Users
import tests/Tests

application : Application
application = Application.{
	migrations: [Users.migration],
	seeder: Seeder.run!,
	tests: Tests.all,
}
