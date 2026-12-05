import pf.Laravel
import pf.Test
import ../models/User as User

Factories := [].{
	count_creates_a_list : Test
	count_creates_a_list = Test.new("count creates a list of models", |{}| {
		users = User.factory().count(3).create!()?
		if users.len() != 3 {
			Err(Framework(Laravel.Failure.from_message("count(3) gave ${users.len().to_str()} models")))
		} else {
			match User.find!(1)? {
				Ok(_) => Ok({})
				Err(NotFound) => Err(Framework(Laravel.Failure.from_message("row 1 is absent")))
			}
		}
	})

	the_next_test_sees_no_row : Test
	the_next_test_sees_no_row = Test.new("the next test sees no row", |{}| {
		match User.find!(1)? {
			Err(NotFound) => Ok({})
			Ok(_) => Err(Framework(Laravel.Failure.from_message("a row of the previous test is in the table")))
		}
	})
}
