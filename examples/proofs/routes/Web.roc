import pf.DB
import pf.Response
import pf.Route
import ../models/MissingRow as MissingRow
import ../models/Note as Note

Web := [].{
	routes : List(Route)
	routes = [
		Route.get("/framework-failure", |_request| {
			_ = MissingRow.find!(1)?
			Ok(Response.json({}))
		}),
		Route.get("/ignored-failures", |_request| {
			for _ in List.repeat({}, 100) {
				_ = MissingRow.find!(1)
			}
			Ok(Response.json({ ignored: 100.U64 }))
		}),
		Route.get("/note-or-404", |_request| {
			note = Note.find_or_fail!(1)?
			Ok(Response.json({ title: note.title() }))
		}),
		Route.get("/duplicate-note", |_request| {
			_ = Note.create!({ title: "taken", author: "ann" })?
			_ = Note.create!({ title: "taken", author: "bob" })?
			Ok(Response.json({}))
		}),
		Route.get("/nested-transaction", |_request| {
			DB.transaction!(|| DB.transaction!(|| Ok(Response.json({}))))
		}),
	]
}
