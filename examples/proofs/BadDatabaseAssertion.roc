app [application] { pf: platform "../../platform/main.roc" }

import pf.Application
import pf.Auth
import pf.Test
import database/Users
import models/User

## Database assertions that fail. The command `test` must report each one and fail its test.
application : Application
application = Application.{
	auth: Auth.session(User.auth),
	migrations: [Users.migration],
	tests: [
		Test.new("assert_database_has with another email", |{}| {
			_ = User.factory().create!()?
			Test.assert_database_has!("users", { email: "other@example.com" })
			Ok({})
		}),
		Test.new("assert_database_missing with a present row", |{}| {
			user = User.factory().create!()?
			Test.assert_database_missing!("users", { email: user.email })
			Ok({})
		}),
		Test.new("a failed database assertion does not stop the test", |{}| {
			Test.assert_database_count!("users", 5)
			_ = User.factory().create!()?
			Test.assert_database_count!("users", 6)
			Ok({})
		}),
		Test.new("a query count that differs", |{}| {
			Test.expects_database_query_count!(1)
			_ = User.factory().create!()?
			Ok({})
		}),
	],
}
