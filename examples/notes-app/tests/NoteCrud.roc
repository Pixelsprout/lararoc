import pf.Nullable
import pf.Test
import ../models/Note as Note
import ../models/User as User

NoteCrud := [].{
	the_index_lists_my_notes_newest_first_15_per_page : Test
	the_index_lists_my_notes_newest_first_15_per_page = Test.new("the index lists my notes newest first 15 per page", |{}| {
		user = User.factory().create!()?
		_ = Note.factory().state(Note.owned_by(user)).count(20).create!()?
		_ = Note.factory().count(3).create!()?
		Test.travel!(Seconds(1))
		newest = Note.factory().state(Note.owned_by(user)).state(|n| { ..n, title: "Newest" }).create!()?
		_ = Test.request("/notes")
			.acting_as(user)
			.send!()
			.assert_inertia!(|page| page
				.component("Notes/Index")
				.has_count("notes.data", 15)
				.equals("notes.total", 21.U64)
				.equals("notes.last_page", 2.U64)
				.equals("notes.data.0.id", newest.id))
		Ok({})
	})

	page_two_has_the_rest : Test
	page_two_has_the_rest = Test.new("page two has the rest", |{}| {
		user = User.factory().create!()?
		_ = Note.factory().state(Note.owned_by(user)).count(20).create!()?
		_ = Test.request("/notes?page=2")
			.acting_as(user)
			.send!()
			.assert_inertia!(|page| page
				.has_count("notes.data", 5)
				.equals("notes.current_page", 2.U64)
				.equals("notes.from", 16.U64))
		Ok({})
	})

	a_user_creates_a_note : Test
	a_user_creates_a_note = Test.new("a user creates a note", |{}| {
		user = User.factory().create!()?
		_ = Test.post("/notes")
			.acting_as(user)
			.form({ title: "Groceries", body: "Milk" })
			.follow_redirects()
			.send!()
			.assert_inertia!(|page| page.flash("toast", { type: "success", message: "Note created." }))
		Test.assert_database_has!("notes", { user_id: user.id, title: "Groceries", body: "Milk" })
		Ok({})
	})

	the_flash_reaches_the_next_page : Test
	the_flash_reaches_the_next_page = Test.new("the flash reaches the next page", |{}| {
		user = User.factory().create!()?
		_ = Test.post("/notes")
			.acting_as(user)
			.form({ title: "Groceries" })
			.follow_redirects()
			.send!()
			.assert_inertia!(|page| page
				.component("Notes/Show")
				.flash("toast", { type: "success", message: "Note created." })
				.equals("note.title", "Groceries"))
		Ok({})
	})

	an_empty_body_is_stored_as_null : Test
	an_empty_body_is_stored_as_null = Test.new("an empty body is stored as null", |{}| {
		user = User.factory().create!()?
		_ = Test.post("/notes").acting_as(user).form({ title: "Only a title", body: "" }).send!()
		none : Nullable(Str)
		none = Null
		Test.assert_database_has!("notes", { title: "Only a title", body: none })
		Ok({})
	})

	a_user_updates_a_note : Test
	a_user_updates_a_note = Test.new("a user updates a note", |{}| {
		user = User.factory().create!()?
		note = Note.factory().state(Note.owned_by(user)).create!()?
		_ = Test.put("/notes/${note.id.to_str()}")
			.acting_as(user)
			.form({ title: "Renamed", body: "New body" })
			.follow_redirects()
			.send!()
			.assert_inertia!(|page| page
				.component("Notes/Show")
				.equals("note.id", note.id)
				.flash("toast", { type: "success", message: "Note updated." }))
		Test.assert_database_has!("notes", { id: note.id, title: "Renamed", body: "New body" })
		Ok({})
	})

	a_user_deletes_a_note : Test
	a_user_deletes_a_note = Test.new("a user deletes a note", |{}| {
		user = User.factory().create!()?
		note = Note.factory().state(Note.owned_by(user)).create!()?
		_ = Test.delete("/notes/${note.id.to_str()}")
			.acting_as(user)
			.follow_redirects()
			.send!()
			.assert_inertia!(|page| page
				.component("Notes/Index")
				.flash("toast", { type: "success", message: "Note deleted." }))
		Test.assert_database_missing!("notes", { id: note.id })
		Ok({})
	})
}
