import pf.Test
import ../models/Note as Note
import ../models/User as User

Ownership := [].{
	a_user_cannot_view_another_users_note : Test
	a_user_cannot_view_another_users_note = Test.new("a user cannot view another user's note", |{}| {
		intruder = User.factory().create!()?
		note = Note.factory().create!()?
		_ = Test.request("/notes/${note.id.to_str()}")
			.acting_as(intruder)
			.header("X-Inertia", "true")
			.send!()
			.assert_status!(403)
			.assert_inertia!(|page| page
				.component("Error")
				.equals("error.message", "This action is unauthorized.")
				.equals("auth.user.id", intruder.id))
		Ok({})
	})

	a_user_cannot_edit_another_users_note : Test
	a_user_cannot_edit_another_users_note = Test.new("a user cannot edit another user's note", |{}| {
		intruder = User.factory().create!()?
		note = Note.factory().create!()?
		_ = Test.request("/notes/${note.id.to_str()}/edit")
			.acting_as(intruder)
			.header("X-Inertia", "true")
			.send!()
			.assert_status!(403)
			.assert_inertia!(|page| page.component("Error"))
		Ok({})
	})

	a_user_cannot_update_another_users_note : Test
	a_user_cannot_update_another_users_note = Test.new("a user cannot update another user's note", |{}| {
		intruder = User.factory().create!()?
		note = Note.factory().create!()?
		_ = Test.put("/notes/${note.id.to_str()}")
			.acting_as(intruder)
			.form({ title: "Taken over" })
			.send!()
			.assert_status!(403)
		Test.assert_database_has!("notes", { id: note.id, title: note.title })
		Ok({})
	})

	a_user_cannot_delete_another_users_note : Test
	a_user_cannot_delete_another_users_note = Test.new("a user cannot delete another user's note", |{}| {
		intruder = User.factory().create!()?
		note = Note.factory().create!()?
		_ = Test.delete("/notes/${note.id.to_str()}").acting_as(intruder).send!().assert_status!(403)
		Test.assert_database_has!("notes", { id: note.id })
		Ok({})
	})

	a_missing_note_is_404 : Test
	a_missing_note_is_404 = Test.new("a missing note is 404", |{}| {
		user = User.factory().create!()?
		_ = Test.request("/notes/999").acting_as(user).send!().assert_status!(404)
		_ = Test.request("/notes/abc").acting_as(user).send!().assert_status!(404)
		Ok({})
	})

	another_users_notes_are_not_listed : Test
	another_users_notes_are_not_listed = Test.new("another user's notes are not listed", |{}| {
		user = User.factory().create!()?
		_ = Note.factory().count(3).create!()?
		_ = Test.request("/notes")
			.acting_as(user)
			.send!()
			.assert_inertia!(|page| page.has_count("notes.data", 0).equals("notes.total", 0.U64))
		Ok({})
	})
}
