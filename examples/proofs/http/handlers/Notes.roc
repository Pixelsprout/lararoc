import pf.Laravel
import pf.Request
import pf.Response
import ../../models/Note as Note

Notes := [].{
	show! : Request => Try(Response, Laravel.Error)
	show! = |request| {
		note : Note
		note = request.model!("note")?
		Ok(Response.json({ title: note.title() }))
	}

	## The route names `thing`, so the `note` binding has no parameter.
	thing! : Request => Try(Response, Laravel.Error)
	thing! = |request| {
		note : Note
		note = request.model!("note")?
		Ok(Response.json({ title: note.title() }))
	}

	paged! : Request => Try(Response, Laravel.Error)
	paged! = |request| {
		per_page = match request.route("per_page") {
			Ok("0") => 0
			Ok("1") => 1
			_ => 15
		}
		notes = Note.query().order_by("id").paginate!(per_page)?
		Ok(Response.json(notes.map(Note.to_prop)))
	}
}
