import pf.DB
import pf.Laravel
import pf.Test
import ../models/Note as Note

Reads := [].{
	find_returns_a_found_row : Test
	find_returns_a_found_row = Test.new("find returns a found row", |{}| {
		_ = Note.create!({ title: "first", author: "ann" })?
		match Note.find!(1)? {
			Ok(note) if note.title() == "first" => Ok({})
			Ok(note) => fail("find(1) gave the title ${note.title()}")
			Err(NotFound) => fail("find(1) gave NotFound")
		}
	})

	find_returns_not_found_inside_ok : Test
	find_returns_not_found_inside_ok = Test.new("find returns NotFound inside Ok", |{}| {
		match Note.find!(99) {
			Ok(Err(NotFound)) => Ok({})
			Ok(Ok(_)) => fail("find(99) gave a row")
			Err(error) => Err(error)
		}
	})

	find_or_fail_aborts_with_404 : Test
	find_or_fail_aborts_with_404 = Test.new("find_or_fail aborts with 404", |{}| {
		match Note.find_or_fail!(99) {
			Err(Abort(404)) => Ok({})
			Err(Abort(status)) => fail("find_or_fail(99) gave Abort(${status.to_str()})")
			Err(error) => Err(error)
			Ok(_) => fail("find_or_fail(99) gave a row")
		}
	})

	find_or_fail_returns_the_row : Test
	find_or_fail_returns_the_row = Test.new("find_or_fail returns the row", |{}| {
		_ = Note.create!({ title: "first", author: "ann" })?
		note = Note.find_or_fail!(1)?
		if note.title() == "first" { Ok({}) } else { fail("find_or_fail(1) gave the title ${note.title()}") }
	})

	first_where_matches_every_field : Test
	first_where_matches_every_field = Test.new("first_where matches every field", |{}| {
		_ = Note.create!({ title: "first", author: "ann" })?
		_ = Note.create!({ title: "second", author: "bob" })?
		match Note.first_where!({ title: "second", author: "bob" })? {
			Ok(note) if note.title() == "second" => {
				match Note.first_where!({ title: "second", author: "ann" })? {
					Err(NotFound) => Ok({})
					Ok(_) => fail("a filter with a wrong author gave a row")
				}
			}
			Ok(note) => fail("first_where gave the title ${note.title()}")
			Err(NotFound) => fail("first_where gave NotFound")
		}
	})

	a_unique_violation_is_a_framework_failure : Test
	a_unique_violation_is_a_framework_failure = Test.new("a unique violation is a framework failure", |{}| {
		_ = Note.create!({ title: "first", author: "ann" })?
		match Note.create!({ title: "first", author: "bob" }) {
			Err(Framework(_)) => Ok({})
			Err(error) => Err(error)
			Ok(_) => fail("a second row with the same title was written")
		}
	})

	an_err_from_the_body_leaves_no_row : Test
	an_err_from_the_body_leaves_no_row = Test.new("an Err from the transaction body leaves no row", |{}| {
		result = DB.transaction!(|| {
			_ = Note.create!({ title: "first", author: "ann" })?
			_ = Note.create!({ title: "second", author: "ann" })?
			Err(Abort(409))
		})
		match result {
			Err(Abort(409)) => expect_absent!("first")
			Err(error) => Err(error)
			Ok(_) => fail("the transaction returned Ok")
		}
	})

	an_ok_from_the_body_keeps_its_rows : Test
	an_ok_from_the_body_keeps_its_rows = Test.new("an Ok from the transaction body keeps its rows", |{}| {
		count = DB.transaction!(|| {
			_ = Note.create!({ title: "first", author: "ann" })?
			_ = Note.create!({ title: "second", author: "ann" })?
			Ok(2.U64)
		})?
		if count != 2 {
			fail("the transaction returned ${count.to_str()}")
		} else {
			_ = Note.find_or_fail!(1)?
			_ = Note.find_or_fail!(2)?
			Ok({})
		}
	})

	a_read_in_the_body_sees_the_insert : Test
	a_read_in_the_body_sees_the_insert = Test.new("a read in the transaction body sees the insert", |{}| {
		result = DB.transaction!(|| {
			_ = Note.create!({ title: "first", author: "ann" })?
			found = Note.first_where!({ title: "first", author: "ann" })?
			Err(Abort(if found.is_ok() { 409 } else { 410 }))
		})
		match result {
			Err(Abort(409)) => expect_absent!("first")
			Err(Abort(410)) => fail("the read in the body did not see the insert")
			Err(error) => Err(error)
			Ok(_) => fail("the transaction returned Ok")
		}
	})

	a_failure_in_the_body_rolls_back : Test
	a_failure_in_the_body_rolls_back = Test.new("a unique violation in the transaction body rolls back", |{}| {
		_ = Note.create!({ title: "taken", author: "ann" })?
		result = DB.transaction!(|| {
			_ = Note.create!({ title: "first", author: "ann" })?
			Note.create!({ title: "taken", author: "bob" })
		})
		match result {
			Err(Framework(_)) => expect_absent!("first")
			Err(error) => Err(error)
			Ok(_) => fail("the transaction returned Ok")
		}
	})

	a_nested_transaction_is_a_framework_failure : Test
	a_nested_transaction_is_a_framework_failure = Test.new("a nested transaction is a framework failure", |{}| {
		inner_failed = DB.transaction!(|| {
			_ = Note.create!({ title: "outer", author: "ann" })?
			inner = DB.transaction!(|| Note.create!({ title: "inner", author: "ann" }))
			match inner {
				Err(Framework(_)) => Ok(Bool.True)
				Err(error) => Err(error)
				Ok(_) => Ok(Bool.False)
			}
		})?
		if !inner_failed {
			fail("the nested transaction returned Ok")
		} else {
			match Note.first_where!({ title: "outer", author: "ann" })? {
				Ok(_) => expect_absent!("inner")
				Err(NotFound) => fail("the outer transaction did not commit")
			}
		}
	})

	find_or_fail_in_a_route_returns_404 : Test
	find_or_fail_in_a_route_returns_404 = Test.new("find_or_fail in a route returns 404", |{}| {
		_ = Test.get!("/note-or-404").assert_status!(404)
		Ok({})
	})

	a_unique_violation_shows_the_original_error : Test
	a_unique_violation_shows_the_original_error = Test.new(
		"a unique violation shows the original error",
		|{}| {
			_ = Test.get!("/duplicate-note")
				.assert_status!(500)
				.assert_see!("UNIQUE constraint failed: notes.title")
				.assert_see!("sqlx_core::error::Error")
			Ok({})
		},
	).with_env("APP_DEBUG", "true")

	a_nested_transaction_shows_its_failure : Test
	a_nested_transaction_shows_its_failure = Test.new(
		"a nested transaction shows its failure",
		|{}| {
			_ = Test.get!("/nested-transaction")
				.assert_status!(500)
				.assert_see!("a nested DB.transaction! is not supported")
			Ok({})
		},
	).with_env("APP_DEBUG", "true")
}

fail : Str -> Try({}, Laravel.Error)
fail = |text| Err(Framework(Laravel.Failure.from_message(text)))

expect_absent! : Str => Try({}, Laravel.Error)
expect_absent! = |title| match Note.first_where!({ title: title })? {
	Err(NotFound) => Ok({})
	Ok(_) => fail("the row ${title} is in the table")
}
