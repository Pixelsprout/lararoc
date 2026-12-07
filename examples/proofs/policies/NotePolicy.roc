import pf.Auth
import pf.PasswordHash
import pf.Timestamp
import ../models/Note as Note
import ../models/User as User

## The proofs notes table has no user id, so the owner is the user whose email is the author.
NotePolicy := [].{
	update : User, Note -> Auth.Access
	update = |user, note| if note.author == user.email Allow else Deny

	anyone : User, Note -> Auth.Access
	anyone = |_user, _note| Allow

	## The user model is a note, which is not the guard model.
	with_a_note_as_user : Note, Note -> Auth.Access
	with_a_note_as_user = |_user, _note| Allow
}

expect NotePolicy.update(user("ann@example.com"), note("ann@example.com")) == Allow
expect NotePolicy.update(user("bob@example.com"), note("ann@example.com")) == Deny

user : Str -> User
user = |email| User.{
	id: 1,
	name: "Ann",
	email,
	email_verified_at: Null,
	password: PasswordHash.{ hash: "" },
	remember_token: Null,
	created_at: Timestamp.from_parts(0, 0),
	updated_at: Timestamp.from_parts(0, 0),
}

note : Str -> Note
note = |author| Note.{ id: 1, title: "a", author, created_at: Timestamp.from_parts(0, 0), updated_at: Timestamp.from_parts(0, 0) }
