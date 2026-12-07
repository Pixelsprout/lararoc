import pf.Auth
import pf.Inertia
import pf.Laravel
import pf.Nullable
import pf.Redirect
import pf.Request
import pf.Response
import ../../models/Note as Note
import ../../policies/NotePolicy as NotePolicy

## Breeze-style resource handlers for one user's notes.
Notes := [].{
	## The validated input of `store!` and `update!`.
	Form : { title : Str, body : Nullable(Str) }

	index! : Request => Try(Response, Laravel.Error)
	index! = |_request| {
		user_id = Auth.id!()?
		notes = Note.query()
			.filter({ user_id: user_id })
			.latest()
			.paginate!(15)?
		Ok(Inertia.render("Notes/Index", { notes: notes.map(Note.to_prop) }))
	}

	create! : Request => Try(Response, Laravel.Error)
	create! = |_request| Ok(Inertia.render("Notes/Create", {}))

	store! : Request => Try(Response, Laravel.Error)
	store! = |request| {
		form : Form
		form = request.validate!(rules)?
		user_id = Auth.id!()?
		note = Note.create!({ user_id: user_id, title: form.title, body: form.body })?
		Ok(Redirect.route("notes.show", { note: note.id }).flash("toast", success("Note created.")))
	}

	show! : Request => Try(Response, Laravel.Error)
	show! = |request| {
		note : Note
		note = request.model!("note")?
		Auth.authorize!(NotePolicy.view, note)?
		Ok(Inertia.render("Notes/Show", { note: note.to_prop() }))
	}

	edit! : Request => Try(Response, Laravel.Error)
	edit! = |request| {
		note : Note
		note = request.model!("note")?
		Auth.authorize!(NotePolicy.update, note)?
		Ok(Inertia.render("Notes/Edit", { note: note.to_prop() }))
	}

	update! : Request => Try(Response, Laravel.Error)
	update! = |request| {
		note : Note
		note = request.model!("note")?
		Auth.authorize!(NotePolicy.update, note)?
		form : Form
		form = request.validate!(rules)?
		updated = note.update!(form)?
		Ok(Redirect.route("notes.show", { note: updated.id }).flash("toast", success("Note updated.")))
	}

	destroy! : Request => Try(Response, Laravel.Error)
	destroy! = |request| {
		note : Note
		note = request.model!("note")?
		Auth.authorize!(NotePolicy.delete, note)?
		note.delete!()?
		Ok(Redirect.route("notes.index", {}).flash("toast", success("Note deleted.")))
	}
}

rules = { title: [Required, String, Max(255)], body: [Nullable, String] }

## The page flash `toast` that the `use-flash-toast` hook shows.
success : Str -> { type : Str, message : Str }
success = |message| { type: "success", message }
