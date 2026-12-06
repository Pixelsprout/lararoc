import pf.Laravel
import pf.Test
import ../models/Note as Note

## `/notes/paged/{per_page}` returns `paginate!` on the notes in id order, each as `{ id, title }`.
Pages := [].{
	all : List(Test)
	all = [
		twenty_rows_make_two_pages,
		the_second_page_is_the_framework_json,
		a_page_past_the_last_is_empty,
		a_bad_page_parameter_gives_page_one,
		a_zero_per_page_becomes_one,
		more_than_thirteen_pages_leave_a_gap,
	]

	twenty_rows_make_two_pages : Test
	twenty_rows_make_two_pages = Test.new("twenty rows make two pages of 15", |{}| {
		create_notes!(20)?
		_ = Test.get!("/notes/paged/15")
			.assert_ok!()
			.assert_json!({ current_page: 1.U64, total: 20.U64, last_page: 2.U64, from: 1.U64, to: 15.U64, per_page: 15.U64, data: [{ title: "n1" }] })
			.assert_see!("\"n15\"")
			.assert_dont_see!("\"n16\"")
		_ = Test.get!("/notes/paged/15?page=2")
			.assert_ok!()
			.assert_json!({ current_page: 2.U64, total: 20.U64, from: 16.U64, to: 20.U64, data: [{ title: "n16" }] })
			.assert_see!("\"n20\"")
			.assert_dont_see!("\"n15\"")
		Ok({})
	})

	# The laravel-rust JSON of Paginator::new(notes 16 to 20, 20, 15, 2) with the keys in Roc order.
	the_second_page_is_the_framework_json : Test
	the_second_page_is_the_framework_json = Test.new("the second page is the framework JSON", |{}| {
		create_notes!(20)?
		_ = Test.get!("/notes/paged/15?page=2&sort=title").assert_see!(second_page)
		Ok({})
	})

	a_page_past_the_last_is_empty : Test
	a_page_past_the_last_is_empty = Test.new("a page past the last is empty", |{}| {
		create_notes!(20)?
		_ = Test.get!("/notes/paged/15?page=3")
			.assert_status!(200)
			.assert_json!({ current_page: 3.U64, last_page: 2.U64, total: 20.U64 })
			.assert_see!("\"data\":[]")
			.assert_see!("\"from\":null")
			.assert_see!("\"to\":null")
		Ok({})
	})

	a_bad_page_parameter_gives_page_one : Test
	a_bad_page_parameter_gives_page_one = Test.new("a missing, zero, or non-numeric page gives page 1", |{}| {
		create_notes!(20)?
		for query in ["", "?page=0", "?page=abc", "?page=-2", "?page="] {
			_ = Test.get!("/notes/paged/15${query}")
				.assert_json!({ current_page: 1.U64, from: 1.U64, data: [{ title: "n1" }] })
		}
		Ok({})
	})

	a_zero_per_page_becomes_one : Test
	a_zero_per_page_becomes_one = Test.new("a per_page of 0 becomes 1", |{}| {
		create_notes!(3)?
		_ = Test.get!("/notes/paged/0?page=2")
			.assert_json!({ per_page: 1.U64, last_page: 3.U64, from: 2.U64, to: 2.U64, data: [{ title: "n2" }] })
			.assert_dont_see!("\"n3\"")
		Ok({})
	})

	more_than_thirteen_pages_leave_a_gap : Test
	more_than_thirteen_pages_leave_a_gap = Test.new("more than thirteen pages leave a gap with a null page", |{}| {
		create_notes!(14)?
		_ = Test.get!("/notes/paged/1")
			.assert_json!({ last_page: 14.U64 })
			.assert_see!("\"label\":\"10\"")
			.assert_dont_see!("\"label\":\"11\"")
			.assert_see!("{\"active\":false,\"label\":\"...\",\"page\":null,\"url\":null}")
			.assert_see!("\"label\":\"13\"")
		Ok({})
	})
}

create_notes! : U64 => Try({}, Laravel.Error)
create_notes! = |last| create_from!(1, last)

create_from! : U64, U64 => Try({}, Laravel.Error)
create_from! = |n, last| if n > last {
	Ok({})
} else {
	_ = Note.create!({ title: "n${n.to_str()}", author: "ann" })?
	create_from!(n + 1, last)
}

second_page : Str
second_page = "{\"current_page\":2,\"data\":[{\"id\":16,\"title\":\"n16\"},{\"id\":17,\"title\":\"n17\"},{\"id\":18,\"title\":\"n18\"},{\"id\":19,\"title\":\"n19\"},{\"id\":20,\"title\":\"n20\"}],\"first_page_url\":\"http://localhost/notes/paged/15?page=1\",\"from\":16,\"last_page\":2,\"last_page_url\":\"http://localhost/notes/paged/15?page=2\",\"links\":[{\"active\":false,\"label\":\"&laquo; Previous\",\"page\":1,\"url\":\"http://localhost/notes/paged/15?page=1\"},{\"active\":false,\"label\":\"1\",\"page\":1,\"url\":\"http://localhost/notes/paged/15?page=1\"},{\"active\":true,\"label\":\"2\",\"page\":2,\"url\":\"http://localhost/notes/paged/15?page=2\"},{\"active\":false,\"label\":\"Next &raquo;\",\"page\":null,\"url\":null}],\"next_page_url\":null,\"path\":\"http://localhost/notes/paged/15\",\"per_page\":15,\"prev_page_url\":\"http://localhost/notes/paged/15?page=1\",\"to\":20,\"total\":20}"
