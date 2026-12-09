import pf.Auth
import pf.Laravel
import pf.Nullable
import pf.Request
import ../../models/Note as Note
import ../../policies/NotePolicy as NotePolicy
import StoreNote

## The note form of `Notes.update!`. Only the owner may submit it.
UpdateNote := { title : Str, body : Nullable(Str) }.{
	parser_for : _

	rules = StoreNote.rules

	authorize! : Request => Try({}, Laravel.Error)
	authorize! = |request| {
		note : Note
		note = request.model!("note")?
		Auth.authorize!(NotePolicy.update, note)
	}
}
