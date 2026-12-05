app [application] { pf: platform "../../platform/main.roc" }

import pf.Application
import tests/Tests

application : Application
application = Application.{
	tests: Tests.all,
}
