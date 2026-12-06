import pf.Laravel
import pf.Nullable
import pf.Test
import ../models/Note as Note
import ../models/User as User

DatabaseAssertions := [].{
	all : List(Test)
	all = [
		has_finds_the_row_of_a_factory_user,
		missing_passes_for_an_absent_row,
		has_matches_a_null_column,
		count_passes_after_two_rows,
		travel_moves_created_at_and_latest_returns_the_newer_row_first,
	]

	has_finds_the_row_of_a_factory_user : Test
	has_finds_the_row_of_a_factory_user = Test.new("assert_database_has finds the row of a factory user", |{}| {
		user = User.factory().create!()?
		Test.assert_database_has!("users", { email: user.email })
		Ok({})
	})

	missing_passes_for_an_absent_row : Test
	missing_passes_for_an_absent_row = Test.new("assert_database_missing passes for an absent row", |{}| {
		_ = User.factory().create!()?
		Test.assert_database_missing!("users", { email: "nobody@example.com" })
		Ok({})
	})

	has_matches_a_null_column : Test
	has_matches_a_null_column = Test.new("assert_database_has matches a null column", |{}| {
		user = User.factory().state(|fields| { ..fields, email_verified_at: Null }).create!()?
		none : Nullable(Str)
		none = Null
		Test.assert_database_has!("users", { email: user.email, email_verified_at: none })
		Ok({})
	})

	count_passes_after_two_rows : Test
	count_passes_after_two_rows = Test.new("assert_database_count passes after two rows", |{}| {
		_ = User.factory().count(2).create!()?
		Test.assert_database_count!("users", 2)
		Ok({})
	})

	# The first travel stops the clock, so the second moves it by exactly one second.
	travel_moves_created_at_and_latest_returns_the_newer_row_first : Test
	travel_moves_created_at_and_latest_returns_the_newer_row_first = Test.new("travel moves created_at and latest returns the newer row first", |{}| {
		Test.travel!(Seconds(1))
		older = Note.create!({ title: "older", author: "ann" })?
		Test.travel!(Seconds(1))
		newer = Note.create!({ title: "newer", author: "ann" })?
		later = newer.created_at.at
		earlier = older.created_at.at
		titles = Note.query().latest().get!()?.map(|note| note.title())
		if later.seconds != earlier.seconds + 1 or later.nanos != earlier.nanos {
			fail("created_at moved from ${earlier.seconds.to_str()}.${earlier.nanos.to_str()} to ${later.seconds.to_str()}.${later.nanos.to_str()}")
		} else if titles != ["newer", "older"] {
			fail("latest gave ${Str.join_with(titles, ", ")}")
		} else {
			Ok({})
		}
	})
}

fail : Str -> Try({}, Laravel.Error)
fail = |text| Err(Framework(Laravel.Failure.from_message(text)))
