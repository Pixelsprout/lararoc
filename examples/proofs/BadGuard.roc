app [application] { pf: platform "../../platform/main.roc" }

import pf.Application
import pf.Auth
import models/Guest

## The session guard on a model without remember_token. The host must stop at start.
application : Application
application = Application.{
	auth: Auth.session(Guest.auth),
}
