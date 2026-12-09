import pf.Auth
import pf.Laravel
import pf.Request
import pf.Response
import ../../models/Note as Note
import ../../policies/NotePolicy as NotePolicy

Policies := [].{
	show! : Request => Try(Response, Laravel.Error)
	show! = |request| {
		note : Note
		note = request.model!("note")?
		Auth.authorize!(NotePolicy.update, note)?
		Ok(Response.json({ title: note.title() }))
	}

	update! : Request => Try(Response, Laravel.Error)
	update! = |request| {
		note : Note
		note = request.model!("note")?
		Auth.authorize!(NotePolicy.update, note)?
		form : { title : Str }
		form = request.validate_with!({ title: [Required, String] })?
		updated = note.update!({ title: form.title })?
		Ok(Response.json({ title: updated.title() }))
	}

	## The ability allows every user, so a 403 for a guest shows that it did not run.
	anyone! : Request => Try(Response, Laravel.Error)
	anyone! = |request| {
		note : Note
		note = request.model!("note")?
		Auth.authorize!(NotePolicy.anyone, note)?
		Ok(Response.json({ title: note.title() }))
	}

	wrong_user! : Request => Try(Response, Laravel.Error)
	wrong_user! = |request| {
		note : Note
		note = request.model!("note")?
		Auth.authorize!(NotePolicy.with_a_note_as_user, note)?
		Ok(Response.json({ title: note.title() }))
	}
}
