import pf.Auth
import pf.Hash
import pf.Laravel
import pf.Test
import ../models/Note as Note
import ../models/User as User
import ../policies/NotePolicy as NotePolicy

Policies := [].{
	all : List(Test)
	all = [
		the_owner_passes_authorize,
		another_user_gets_403_and_the_inertia_error_page,
		another_user_gets_a_json_403,
		a_guest_gets_403_and_the_ability_does_not_run,
		a_guest_gets_403_before_the_table_check,
		a_deny_on_a_write_route_leaves_the_row,
		authorize_outside_a_request_fails,
	]

	the_owner_passes_authorize : Test
	the_owner_passes_authorize = Test.new("Auth.authorize! lets the owner through", |{}| {
		ann = user!("ann@example.com")?
		note = Note.create!({ title: "Ann's", author: "ann@example.com" })?
		_ = Test.request("/policy/notes/${note.id.to_str()}").acting_as(ann).send!().assert_ok!().assert_json!({ title: "Ann's" })
		Ok({})
	})

	another_user_gets_403_and_the_inertia_error_page : Test
	another_user_gets_403_and_the_inertia_error_page = Test.new("Auth.authorize! gives another user 403, and an Inertia request the error page", |{}| {
		bob = user!("bob@example.com")?
		note = Note.create!({ title: "Ann's", author: "ann@example.com" })?
		path = "/policy/notes/${note.id.to_str()}"
		_ = Test.request(path).acting_as(bob).send!().assert_status!(403).assert_see!("This action is unauthorized.")
		_ = Test.request(path).header("X-Inertia", "true").acting_as(bob).send!()
			.assert_status!(403)
			.assert_inertia!(|page| page.component("Error"))
			.assert_json!({ props: { error: { status: 403.U16, message: "This action is unauthorized." } } })
		Ok({})
	})

	another_user_gets_a_json_403 : Test
	another_user_gets_a_json_403 = Test.new("Auth.authorize! gives a JSON request from another user 403 with the message", |{}| {
		bob = user!("bob@example.com")?
		note = Note.create!({ title: "Ann's", author: "ann@example.com" })?
		_ = Test.request("/policy/notes/${note.id.to_str()}").header("Accept", "application/json").acting_as(bob).send!()
			.assert_status!(403)
			.assert_json!({ message: "This action is unauthorized." })
		Ok({})
	})

	a_guest_gets_403_and_the_ability_does_not_run : Test
	a_guest_gets_403_and_the_ability_does_not_run = Test.new("Auth.authorize! gives a guest 403 and does not run the ability", |{}| {
		note = Note.create!({ title: "Ann's", author: "ann@example.com" })?
		_ = Test.request("/policy/anyone/${note.id.to_str()}").header("Accept", "application/json").send!()
			.assert_status!(403)
			.assert_json!({ message: "This action is unauthorized." })
		Ok({})
	})

	a_guest_gets_403_before_the_table_check : Test
	a_guest_gets_403_before_the_table_check = Test.new("Auth.authorize! gives a guest 403 when the user model is not the guard model", |{}| {
		ann = user!("ann@example.com")?
		note = Note.create!({ title: "Ann's", author: "ann@example.com" })?
		path = "/policy/wrong-user/${note.id.to_str()}"
		_ = Test.request(path).header("Accept", "application/json").send!()
			.assert_status!(403)
			.assert_json!({ message: "This action is unauthorized." })
		_ = Test.request(path).acting_as(ann).send!().assert_status!(500).assert_see!("the guard table is users")
		Ok({})
	})

	a_deny_on_a_write_route_leaves_the_row : Test
	a_deny_on_a_write_route_leaves_the_row = Test.new("a deny on a write route leaves the row unchanged", |{}| {
		bob = user!("bob@example.com")?
		note = Note.create!({ title: "Ann's", author: "ann@example.com" })?
		_ = Test.put("/policy/notes/${note.id.to_str()}").form({ title: "Bob's" }).acting_as(bob).send!().assert_status!(403)
		Test.assert_database_has!("notes", { id: note.id, title: "Ann's" })
		Ok({})
	})

	authorize_outside_a_request_fails : Test
	authorize_outside_a_request_fails = Test.new("Auth.authorize! outside a request is a framework failure", |{}| {
		note = Note.create!({ title: "Ann's", author: "ann@example.com" })?
		match Auth.authorize!(NotePolicy.anyone, note) {
			Err(Framework(_)) => Ok({})
			_ => Err(Abort(599))
		}
	})
}

user! : Str => Try(User, Laravel.Error)
user! = |email| User.create!({ name: "Someone", email, email_verified_at: Null, password: Hash.make!("secret-pass")? })
