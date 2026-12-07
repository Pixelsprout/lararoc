import pf.Auth
import pf.PasswordHash
import pf.Timestamp
import ../models/Note as Note
import ../models/User as User

## Only the owner of a note views, updates, or deletes it.
NotePolicy := [].{
	view : User, Note -> Auth.Access
	view = owns

	update : User, Note -> Auth.Access
	update = owns

	delete : User, Note -> Auth.Access
	delete = owns
}

owns : User, Note -> Auth.Access
owns = |user, note| if user.id == note.user_id Allow else Deny

expect NotePolicy.view(user(1), note(1)) == Allow
expect NotePolicy.view(user(2), note(1)) == Deny
expect NotePolicy.update(user(2), note(1)) == Deny
expect NotePolicy.delete(user(2), note(1)) == Deny

user : I64 -> User
user = |id| User.{
	id,
	name: "Ann",
	email: "ann@example.com",
	email_verified_at: Null,
	password: PasswordHash.{ hash: "" },
	remember_token: Null,
	created_at: Timestamp.from_parts(0, 0),
	updated_at: Timestamp.from_parts(0, 0),
}

note : I64 -> Note
note = |user_id| Note.{
	id: 1,
	user_id,
	title: "a",
	body: Null,
	created_at: Timestamp.from_parts(0, 0),
	updated_at: Timestamp.from_parts(0, 0),
}
