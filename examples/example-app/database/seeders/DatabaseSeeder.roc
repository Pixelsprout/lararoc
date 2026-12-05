import pf.Laravel
import ../../models/User as User

DatabaseSeeder := [].{
	run! : {} => Try({}, Laravel.Error)
	run! = |{}| {
		_user = User.factory()
			.state(|user| { ..user, name: "Test User", email: "test@example.com" })
			.create!()?
		Ok({})
	}
}
