import pf.Inertia
import pf.Laravel
import pf.Query
import pf.Test
import ../models/MissingRow as MissingRow
import ../models/Note as Note

Queries := [].{
	all : List(Test)
	all = [
		get_returns_the_rows_of_the_chain,
		the_chain_needs_no_annotation,
		first_returns_the_first_row_in_order,
		first_returns_not_found_inside_ok,
		first_on_a_missing_table_is_a_framework_failure,
		count_and_exists_follow_the_filter,
		a_wrong_operator_fails_the_read,
		a_row_update_returns_the_row_and_changes_no_other,
		a_row_update_of_a_deleted_row_is_a_framework_failure,
		a_row_delete_of_a_deleted_row_is_ok,
		a_chain_update_and_delete_return_the_row_counts,
		a_chain_write_with_a_limit_is_a_framework_failure,
		the_paginator_needs_no_annotation,
	]

	get_returns_the_rows_of_the_chain : Test
	get_returns_the_rows_of_the_chain = Test.new("get returns the rows of the chain", |{}| {
		create_notes!()?
		notes = Note.query().filter({ author: "ann" }).order_by_desc("title").offset(1).limit(2).get!()?
		titles = notes.map(|note| note.title())
		if titles == ["c", "a"] { Ok({}) } else { fail("get gave ${Str.join_with(titles, ", ")}") }
	})

	# The notes table has no user_id column, so the query compiles and fails at its run.
	the_chain_needs_no_annotation : Test
	the_chain_needs_no_annotation = Test.new("the chain needs no annotation", |{}| {
		match Note.query().filter({ user_id: 1 }).latest().limit(15).get!() {
			Err(Framework(_)) => Ok({})
			Err(error) => Err(error)
			Ok(notes) => fail("a filter on a missing column gave ${notes.len().to_str()} rows")
		}
	})

	first_returns_the_first_row_in_order : Test
	first_returns_the_first_row_in_order = Test.new("first returns the first row in order", |{}| {
		create_notes!()?
		match Note.query().filter_by("author", NotIn(["bob"])).order_by_desc("title").first!()? {
			Ok(note) if note.title() == "d" => Ok({})
			Ok(note) => fail("first gave ${note.title()}")
			Err(NotFound) => fail("first gave NotFound")
		}
	})

	first_returns_not_found_inside_ok : Test
	first_returns_not_found_inside_ok = Test.new("first returns NotFound inside Ok", |{}| {
		create_notes!()?
		match Note.query().filter({ author: "cat" }).first!() {
			Ok(Err(NotFound)) => Ok({})
			Ok(Ok(note)) => fail("first gave ${note.title()}")
			Err(error) => Err(error)
		}
	})

	first_on_a_missing_table_is_a_framework_failure : Test
	first_on_a_missing_table_is_a_framework_failure = Test.new("first on a missing table is a framework failure", |{}| {
		match MissingRow.query().first!() {
			Err(Framework(_)) => Ok({})
			Err(error) => Err(error)
			Ok(_) => fail("first on a missing table gave Ok")
		}
	})

	count_and_exists_follow_the_filter : Test
	count_and_exists_follow_the_filter = Test.new("count and exists follow the filter", |{}| {
		create_notes!()?
		ann = Note.query().filter({ author: "ann" }).count!()?
		between = Note.query().filter_by("id", Between(2, 3)).count!()?
		bob = Note.query().filter({ author: "bob" }).exists!()?
		cat = Note.query().filter({ author: "cat" }).exists!()?
		if ann == 3 and between == 2 and bob and !cat {
			Ok({})
		} else {
			fail("count gave ${ann.to_str()} and ${between.to_str()}")
		}
	})

	a_wrong_operator_fails_the_read : Test
	a_wrong_operator_fails_the_read = Test.new("a wrong operator fails the read", |{}| {
		match Note.query().filter_by("id", Gte(2)).count!() {
			Err(Framework(_)) => Ok({})
			Err(error) => Err(error)
			Ok(count) => fail("a wrong operator gave the count ${count.to_str()}")
		}
	})

	a_row_update_returns_the_row_and_changes_no_other : Test
	a_row_update_returns_the_row_and_changes_no_other = Test.new("a row update returns the row and changes no other", |{}| {
		create_notes!()?
		b = first_titled!("b")?
		updated = b.update!({ title: "bb" })?
		titles = Note.query().order_by("id").get!()?.map(|note| note.title())
		if updated.id() == b.id() and updated.title() == "bb" and updated.author() == "bob" and titles == ["a", "bb", "c", "d"] {
			Ok({})
		} else {
			fail("the update gave ${updated.title()} and ${Str.join_with(titles, ", ")}")
		}
	})

	a_row_update_of_a_deleted_row_is_a_framework_failure : Test
	a_row_update_of_a_deleted_row_is_a_framework_failure = Test.new("a row update of a deleted row is a framework failure", |{}| {
		create_notes!()?
		b = first_titled!("b")?
		b.delete!()?
		match b.update!({ title: "bb" }) {
			Err(Framework(_)) => Ok({})
			Err(error) => Err(error)
			Ok(note) => fail("the update of a deleted row gave ${note.title()}")
		}
	})

	a_row_delete_of_a_deleted_row_is_ok : Test
	a_row_delete_of_a_deleted_row_is_ok = Test.new("a row delete of a deleted row is ok", |{}| {
		create_notes!()?
		b = first_titled!("b")?
		b.delete!()?
		b.delete!()?
		count = Note.query().count!()?
		if count == 3 { Ok({}) } else { fail("the deletes left ${count.to_str()} rows") }
	})

	a_chain_update_and_delete_return_the_row_counts : Test
	a_chain_update_and_delete_return_the_row_counts = Test.new("a chain update and delete return the row counts", |{}| {
		create_notes!()?
		updated = Note.query().filter({ author: "ann" }).update!({ author: "amy" })?
		none = Note.query().filter({ author: "cat" }).update!({ author: "amy" })?
		deleted = Note.query().filter_by("title", In(["a", "b"])).delete!()?
		authors = Note.query().order_by("id").get!()?.map(|note| note.author())
		if updated == 3 and none == 0 and deleted == 2 and authors == ["amy", "amy"] {
			Ok({})
		} else {
			fail("the chain writes gave ${updated.to_str()}, ${none.to_str()}, ${deleted.to_str()}, and ${Str.join_with(authors, ", ")}")
		}
	})

	a_chain_write_with_a_limit_is_a_framework_failure : Test
	a_chain_write_with_a_limit_is_a_framework_failure = Test.new("a chain write with a limit is a framework failure", |{}| {
		create_notes!()?
		match Note.query().limit(1).delete!() {
			Err(Framework(_)) => Ok({})
			Err(error) => Err(error)
			Ok(count) => fail("a delete with a limit gave ${count.to_str()}")
		}
	})

	# The notes table has no user_id column, so the query compiles and fails at its run.
	the_paginator_needs_no_annotation : Test
	the_paginator_needs_no_annotation = Test.new("the paginator needs no annotation", |{}| {
		match Note.query().filter({ user_id: 1 }).latest().paginate!(15) {
			Err(Framework(_)) => Ok({})
			Err(error) => Err(error)
			Ok(notes) => {
				_ = Inertia.render("Notes/Index", { notes: notes.map(Note.to_prop) })
				fail("a filter on a missing column gave a page")
			}
		}
	})
}

first_titled! : Str => Try(Note, Laravel.Error)
first_titled! = |title| match Note.query().filter({ title: title }).first!()? {
	Ok(note) => Ok(note)
	Err(NotFound) => Err(Framework(Laravel.Failure.from_message("no note ${title}")))
}

create_notes! : () => Try({}, Laravel.Error)
create_notes! = || {
	_ = Note.create!({ title: "a", author: "ann" })?
	_ = Note.create!({ title: "b", author: "bob" })?
	_ = Note.create!({ title: "c", author: "ann" })?
	_ = Note.create!({ title: "d", author: "ann" })?
	Ok({})
}

fail : Str -> Try({}, Laravel.Error)
fail = |text| Err(Framework(Laravel.Failure.from_message(text)))

expect Note.query().chain == { table: "notes", conditions: [], orders: [], limit: All, offset: 0 }
expect Note.query().problems == []

expect Note.query().filter({ title: "a", author: "ann" }).filter({ title: "b" }).chain.conditions == [
	{ column: "author", operator: Eq(Text("ann")) },
	{ column: "title", operator: Eq(Text("a")) },
	{ column: "title", operator: Eq(Text("b")) },
]

expect Note.query().filter_by("id", Eq(1)).chain.conditions == [{ column: "id", operator: Eq(BigInteger(1)) }]
expect Note.query().filter_by("id", Ne(1)).chain.conditions == [{ column: "id", operator: Ne(BigInteger(1)) }]
expect Note.query().filter_by("id", Lt(2)).chain.conditions == [{ column: "id", operator: Lt(BigInteger(2)) }]
expect Note.query().filter_by("id", Le(2)).chain.conditions == [{ column: "id", operator: Le(BigInteger(2)) }]
expect Note.query().filter_by("id", Gt(2)).chain.conditions == [{ column: "id", operator: Gt(BigInteger(2)) }]
expect Note.query().filter_by("id", Ge(2)).chain.conditions == [{ column: "id", operator: Ge(BigInteger(2)) }]
expect Note.query().filter_by("author", In(["ann", "bob"])).chain.conditions == [{ column: "author", operator: InList([Text("ann"), Text("bob")]) }]
expect Note.query().filter_by("author", NotIn(["ann"])).chain.conditions == [{ column: "author", operator: NotInList([Text("ann")]) }]
expect Note.query().filter_by("id", Between(2, 4)).chain.conditions == [{ column: "id", operator: Between(BigInteger(2), BigInteger(4)) }]
expect Note.query().filter_by("title", Like("fir%")).chain.conditions == [{ column: "title", operator: Like("fir%") }]
expect Note.query().filter_by("title", IsNull).chain.conditions == [{ column: "title", operator: IsNull }]
expect Note.query().filter_by("title", IsNotNull).chain.conditions == [{ column: "title", operator: IsNotNull }]

expect Note.query().latest().oldest().order_by("title").order_by_desc("id").chain.orders == [
	{ column: "created_at", direction: Desc },
	{ column: "created_at", direction: Asc },
	{ column: "title", direction: Asc },
	{ column: "id", direction: Desc },
]

expect {
	chain = Note.query().limit(15).offset(30).chain
	chain.limit == Limit(15) and chain.offset == 30
}

expect Note.query().filter_by("id", Eq(user_id)).chain.conditions == [{ column: "id", operator: Eq(BigInteger(7)) }]
expect Note.query().filter_by("id", Gt(2.5)).chain.conditions == [{ column: "id", operator: Gt(Double(2.5)) }]

expect Note.query().filter("ann").problems.len() == 1
expect Note.query().filter_by("id", Gte(2)).problems == ["filter_by has no operator Gte with this payload"]
expect Note.query().filter_by("id", Like(2)).problems == ["filter_by has no operator Like with this payload"]
expect Note.query().filter_by("id", 2).problems == ["the operator of filter_by is not a tag; write an operator such as Eq(value)"]

user_id : I64
user_id = 7

expect Query.page_rows(1, 15, 0) == Skip
expect Query.page_rows(1, 15, 20) == Fetch({ limit: 15, offset: 0 })
expect Query.page_rows(2, 15, 20) == Fetch({ limit: 15, offset: 15 })
expect Query.page_rows(3, 15, 20) == Skip
expect Query.page_rows(2, 10, 20) == Fetch({ limit: 10, offset: 10 })
expect Query.page_rows(3, 10, 20) == Skip
expect Query.page_rows(4294967295, 1099511627776, 20) == Skip
