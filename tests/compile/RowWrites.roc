app [application] { pf: platform "../../platform/main.roc" }

import pf.Application
import pf.Hash
import pf.Laravel
import models/Note
import models/User

## A model needs only the two-line forwarding entries for the row and chain writes.
seed! : {} => Try({}, Laravel.Error)
seed! = |{}| {
	note = Note.create!({ title: "A", body: Null })?
	form = { title: "B", body: Value("b") }
	updated = note.update!(form)?
	updated.delete!()?
	_changed = Note.query().filter({ title: "B" }).update!({ title: "C" })?
	_deleted = Note.query().filter_by("id", Gt(1)).delete!()?

	user = User.create!({ name: "A", email: "a@example.com", email_verified_at: Null, password: Hash.make!("password")? })?
	renamed = user.update!({ name: "B" })?
	renamed.delete!()?
	Ok({})
}

application : Application
application = Application.{ seeder: seed! }
