import pf.Laravel
import ../models/User as User

Seeder := [].{
	run! : {} => Try({}, Laravel.Error)
	run! = |{}| {
		_users = User.factory().count(2).create!()?
		Err(Abort(500))
	}
}
