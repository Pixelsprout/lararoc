import pf.Hash
import pf.Laravel
import pf.Test
import pf.TestResponse
import ../models/Note as Note
import ../models/User as User

InputTypes := [].{
	all : List(Test)
	all = [
		an_input_type_reads_its_validated_fields,
		a_deny_from_authorize_comes_before_the_rules,
		a_guest_gets_401_before_the_rules,
		authorize_and_the_handler_find_the_note_once,
	]

	an_input_type_reads_its_validated_fields : Test
	an_input_type_reads_its_validated_fields = Test.new("validate! reads the fields of the annotated input type with its rules", |{}| {
		_ = post_json!("/input/notes", "{\"title\":\"Hi\",\"author\":\"ann@example.com\"}")
			.assert_ok!()
			.assert_json!({ title: "Hi", author: "ann@example.com" })
		_ = post_json!("/input/notes", "{\"title\":\"\",\"author\":\"ann@example.com\"}")
			.assert_status!(422)
			.assert_json!({ errors: { title: ["The title field is required."] } })
		_ = Note.create!({ title: "Taken", author: "ann@example.com" })?
		_ = post_json!("/input/notes", "{\"title\":\"Taken\",\"author\":\"ann@example.com\"}")
			.assert_status!(422)
			.assert_json!({ errors: { title: ["The title has already been taken."] } })
		Ok({})
	})

	a_deny_from_authorize_comes_before_the_rules : Test
	a_deny_from_authorize_comes_before_the_rules = Test.new("validate! runs authorize! first, so a deny gives 403 and not validation errors", |{}| {
		ann = user!("ann@example.com")?
		bob = user!("bob@example.com")?
		note = Note.create!({ title: "Ann's", author: "ann@example.com" })?
		path = "/input/notes/${note.id.to_str()}"
		_ = put_json!(path, "{\"title\":\"\"}", bob)
			.assert_status!(403)
			.assert_json!({ message: "This action is unauthorized." })
		_ = put_json!(path, "{\"title\":\"\"}", ann)
			.assert_status!(422)
			.assert_json!({ errors: { title: ["The title field is required."] } })
		_ = put_json!(path, "{\"title\":\"Ann's list\"}", ann)
			.assert_ok!()
			.assert_json!({ title: "Ann's list" })
		Ok({})
	})

	## The four queries: the guard's user, the note, and the update with its read back.
	authorize_and_the_handler_find_the_note_once : Test
	authorize_and_the_handler_find_the_note_once = Test.new("authorize! and the handler find the note with one query", |{}| {
		ann = user!("ann@example.com")?
		note = Note.create!({ title: "Ann's", author: "ann@example.com" })?
		Test.expects_database_query_count!(4)
		_ = put_json!("/input/notes/${note.id.to_str()}", "{\"title\":\"Ann's list\"}", ann)
			.assert_ok!()
			.assert_json!({ title: "Ann's list" })
		Ok({})
	})

	a_guest_gets_401_before_the_rules : Test
	a_guest_gets_401_before_the_rules = Test.new("an authorize! that needs a logged-in user gives a guest 401 and not validation errors", |{}| {
		ann = user!("ann@example.com")?
		_ = post_json!("/input/drafts", "{\"title\":\"\"}")
			.assert_status!(401)
		_ = Test.request("/input/drafts").method("POST").header("content-type", "application/json").header("accept", "application/json").acting_as(ann).body("{\"title\":\"Draft\"}").send!()
			.assert_ok!()
			.assert_json!({ title: "Draft" })
		Ok({})
	})
}

post_json! : Str, Str => TestResponse
post_json! = |path, body|
	Test.request(path).method("POST").header("content-type", "application/json").header("accept", "application/json").body(body).send!()

put_json! : Str, Str, User => TestResponse
put_json! = |path, body, user|
	Test.request(path).method("PUT").header("content-type", "application/json").header("accept", "application/json").acting_as(user).body(body).send!()

user! : Str => Try(User, Laravel.Error)
user! = |email| User.create!({ name: "Someone", email, email_verified_at: Null, password: Hash.make!("secret-pass")? })
