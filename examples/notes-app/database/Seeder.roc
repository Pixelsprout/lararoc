import pf.Laravel
import ../models/Note as Note
import ../models/User as User

Seeder := [].{
	## One user, test@example.com with the password "password", who owns 30 notes.
	run! : {} => Try({}, Laravel.Error)
	run! = |{}| {
		user = User.factory().state(|fields| { ..fields, name: "Test User", email: "test@example.com" }).create!()?
		_ = Note.factory().state(Note.owned_by(user)).count(30).create!()?
		Ok({})
	}
}
