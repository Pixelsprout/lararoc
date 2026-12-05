app [application] { pf: platform "../../platform/main.roc" }

import pf.Application
import routes/Api
import tests/Tests

application : Application
application = Application.{
	routing: Application.Routing.{
		api: Api.routes,
	},
	tests: Tests.all,
}
