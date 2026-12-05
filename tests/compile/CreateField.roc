app [application] { pf: platform "../../platform/main.roc" }

import pf.Application
import pf.Hash
import pf.Laravel
import models/User

seed! : {} => Try({}, Laravel.Error)
seed! = |{}| {
	_user = User.create!({ name: "A", emial: "a@example.com", email_verified_at: Null, password: Hash.make!("password")? })?
	Ok({})
}

application : Application
application = Application.{ seeder: seed! }
