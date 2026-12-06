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
}
