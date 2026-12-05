app [application] { pf: platform "../../platform/main.roc" }

import pf.Application
import pf.Laravel
import models/User

seed! : {} => Try({}, Laravel.Error)
seed! = |{}| {
	_user = User.factory().state(|user| { ..user, nmae: "Test User" }).create!()?
	Ok({})
}

application : Application
application = Application.{ seeder: seed! }
