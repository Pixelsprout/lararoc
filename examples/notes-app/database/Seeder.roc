import pf.Laravel
import ../models/User as User

Seeder := [].{
	## One user, test@example.com with the password "password".
	run! : {} => Try({}, Laravel.Error)
	run! = |{}| {
		_ = User.factory().state(|fields| { ..fields, name: "Test User", email: "test@example.com" }).create!()?
		Ok({})
	}
}
