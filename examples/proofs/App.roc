app [application] { pf: platform "../../platform/main.roc" }

import pf.Application
import routes/Api
import routes/Web
import tests/Tests

application : Application
application = Application.{
	routing: Application.Routing.{
		web: Web.routes,
		api: Api.routes,
	},
	tests: Tests.all,
}
