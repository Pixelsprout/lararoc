import pf.Auth
import pf.Inertia
import pf.Laravel
import pf.Redirect
import pf.Request
import ../../models/Note as Note
import ../../policies/NotePolicy as NotePolicy
import ../requests/StoreNote as StoreNote
import ../requests/UpdateNote as UpdateNote

## Breeze-style resource handlers for one user's notes.
Notes := [].{
	index! : Request => Try(Inertia.Page, Laravel.Error)
	index! = |_request| {
		user_id = Auth.id!()?
		notes = Note.query()
			.filter({ user_id: user_id })
			.latest()
			.paginate!(15)?
		Ok(Inertia.render("Notes/Index", { notes: notes.map(Note.to_prop) }))
	}

	create! : Request => Try(Inertia.Page, Laravel.Error)
	create! = |_request| Ok(Inertia.render("Notes/Create", {}))

	store! : Request => Try(Redirect, Laravel.Error)
	store! = |request| {
		form : StoreNote
		form = request.validate!()?
		user_id = Auth.id!()?
		note = Note.create!({ user_id: user_id, title: form.title, body: form.body })?
		Redirect.route("notes.show", { note: note.id })
			.flash("toast", success("Note created."))
			|> Ok
	}

	show! : Request => Try(Inertia.Page, Laravel.Error)
	show! = |request| {
		note : Note
		note = request.model!("note")?
		Auth.authorize!(NotePolicy.view, note)?
		Ok(Inertia.render("Notes/Show", { note: note.to_prop() }))
	}

	edit! : Request => Try(Inertia.Page, Laravel.Error)
	edit! = |request| {
		note : Note
		note = request.model!("note")?
		Auth.authorize!(NotePolicy.update, note)?
		Ok(Inertia.render("Notes/Edit", { note: note.to_prop() }))
	}

	update! : Request => Try(Redirect, Laravel.Error)
	update! = |request| {
		form : UpdateNote
		form = request.validate!()?
		note : Note
		note = request.model!("note")?
		updated = note.update!({ title: form.title, body: form.body })?
		Redirect.route("notes.show", { note: updated.id })
			.flash("toast", success("Note updated."))
			|> Ok
	}

	destroy! : Request => Try(Redirect, Laravel.Error)
	destroy! = |request| {
		note : Note
		note = request.model!("note")?
		Auth.authorize!(NotePolicy.delete, note)?
		note.delete!()?
		Redirect.route("notes.index", {})
			.flash("toast", success("Note deleted."))
			|> Ok
	}
}

## The page flash `toast` that the `use-flash-toast` hook shows.
success : Str -> { type : Str, message : Str }
success = |message| { type: "success", message }
