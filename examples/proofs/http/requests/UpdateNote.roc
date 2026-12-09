import pf.Auth
import pf.Laravel
import pf.Request
import ../../models/Note as Note
import ../../policies/NotePolicy as NotePolicy

UpdateNote := { title : Str }.{
	parser_for : _

	rules = || { title: [Required, String, Max(255)] }

	authorize! : Request => Try({}, Laravel.Error)
	authorize! = |request| {
		note : Note
		note = request.model!("note")?
		Auth.authorize!(NotePolicy.update, note)
	}
}
