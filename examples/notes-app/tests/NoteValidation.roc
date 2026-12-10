import pf.Test
import ../models/Note as Note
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

	a_shouted_title_redirects_back_with_errors_and_old_input : Test
	a_shouted_title_redirects_back_with_errors_and_old_input = Test.new("a shouted title redirects back with errors and old input", |{}| {
		user = User.factory().create!()?
		_ = Test.post("/notes")
			.acting_as(user)
			.from("/notes/create")
			.form({ title: "BUY MILK", body: "Two litres" })
			.send!()
			.assert_redirect_to!("/notes/create")
			.assert_invalid!(["title"])
			.assert_session_has_input!("title", "BUY MILK")
			.assert_session_has_input!("body", "Two litres")
		Test.assert_database_count!("notes", 0)
		Ok({})
	})

	the_app_rule_message_reaches_the_page : Test
	the_app_rule_message_reaches_the_page = Test.new("the app rule message reaches the page", |{}| {
		user = User.factory().create!()?
		_ = Test.post("/notes")
			.acting_as(user)
			.from("/notes/create")
			.form({ title: "BUY MILK" })
			.follow_redirects()
			.send!()
			.assert_inertia!(|page| page
				.component("Notes/Create")
				.equals("errors.title", "The title must not be all capitals."))
		Ok({})
	})

	a_shouted_title_gets_422 : Test
	a_shouted_title_gets_422 = Test.new("a shouted title gets 422", |{}| {
		user = User.factory().create!()?
		_ = Test.post("/notes")
			.acting_as(user)
			.json({ title: "BUY MILK" })
			.send!()
			.assert_status!(422)
			.assert_json!({ message: "The title must not be all capitals.", errors: { title: ["The title must not be all capitals."] } })
		Ok({})
	})

	the_update_form_has_the_same_app_rule : Test
	the_update_form_has_the_same_app_rule = Test.new("the update form has the same app rule", |{}| {
		user = User.factory().create!()?
		note = Note.factory_for(user).create!()?
		_ = Test.put("/notes/${note.id.to_str()}")
			.acting_as(user)
			.json({ title: "BUY MILK" })
			.send!()
			.assert_status!(422)
			.assert_json!({ errors: { title: ["The title must not be all capitals."] } })
		Ok({})
	})

	a_long_shouted_title_gets_both_messages_in_order : Test
	a_long_shouted_title_gets_both_messages_in_order = Test.new("a long shouted title gets both messages in order", |{}| {
		user = User.factory().create!()?
		_ = Test.post("/notes")
			.acting_as(user)
			.json({ title: Str.repeat("A", 256) })
			.send!()
			.assert_status!(422)
			.assert_json!({ message: "The title field must not be greater than 255 characters. (and 1 more error)", errors: { title: ["The title field must not be greater than 255 characters.", "The title must not be all capitals."] } })
		Ok({})
	})
}
