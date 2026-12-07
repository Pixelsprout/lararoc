import pf.Test
import ../models/User as User

NoteValidation := [].{
	a_note_needs_a_title : Test
	a_note_needs_a_title = Test.new("a note needs a title", |{}| {
		user = User.factory().create!()?
		_ = Test.post("/notes")
			.acting_as(user)
			.from("/notes/create")
			.form({ title: "", body: "Milk" })
			.send!()
			.assert_redirect_to!("/notes/create")
			.assert_invalid!(["title"])
			.assert_session_has_input!("body", "Milk")
		Test.assert_database_count!("notes", 0)
		Ok({})
	})

	a_title_has_at_most_255_characters : Test
	a_title_has_at_most_255_characters = Test.new("a title has at most 255 characters", |{}| {
		user = User.factory().create!()?
		_ = Test.post("/notes")
			.acting_as(user)
			.from("/notes/create")
			.form({ title: Str.repeat("a", 256) })
			.send!()
			.assert_invalid!(["title"])
		Ok({})
	})

	the_errors_reach_the_page : Test
	the_errors_reach_the_page = Test.new("the errors reach the page", |{}| {
		user = User.factory().create!()?
		# The final GET of `follow_redirects` takes the flashed errors into the page, so
		# `assert_invalid!` fails there. Check the `errors` prop instead.
		_ = Test.post("/notes")
			.acting_as(user)
			.from("/notes/create")
			.form({ title: "" })
			.follow_redirects()
			.send!()
			.assert_inertia!(|page| page
				.component("Notes/Create")
				.equals("errors.title", "The title field is required."))
		Ok({})
	})

	a_json_request_gets_422 : Test
	a_json_request_gets_422 = Test.new("a json request gets 422", |{}| {
		user = User.factory().create!()?
		_ = Test.post("/notes")
			.acting_as(user)
			.json({ title: "" })
			.send!()
			.assert_status!(422)
			.assert_json!({ errors: { title: ["The title field is required."] } })
		Ok({})
	})
}
