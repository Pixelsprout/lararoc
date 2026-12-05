app [application] { pf: platform "../../platform/main.roc" }

import pf.Application
import routes/Web
import tests/Tests

application : Application
application = Application.{
	routing: Application.Routing.{
		web: Web.routes,
	},
	tests: Tests.all,
}
