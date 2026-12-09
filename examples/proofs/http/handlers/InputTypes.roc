import pf.Laravel
import pf.Request
import pf.Response
import ../../models/Note as Note
import ../requests/StoreDraft as StoreDraft
import ../requests/StoreNote as StoreNote
import ../requests/UpdateNote as UpdateNote

InputTypes := [].{
	store! : Request => Try(Response, Laravel.Error)
	store! = |request| {
		form : StoreNote
		form = request.validate!()?
		Ok(Response.json({ title: form.title, author: form.author }))
	}

	update! : Request => Try(Response, Laravel.Error)
	update! = |request| {
		form : UpdateNote
		form = request.validate!()?
		note : Note
		note = request.model!("note")?
		updated = note.update!({ title: form.title })?
		Ok(Response.json({ title: updated.title() }))
	}

	draft! : Request => Try(Response, Laravel.Error)
	draft! = |request| {
		form : StoreDraft
		form = request.validate!()?
		Ok(Response.json({ title: form.title }))
	}
}
