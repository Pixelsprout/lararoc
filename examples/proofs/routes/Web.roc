import pf.DB
import pf.Inertia
import pf.Nullable
import pf.Response
import pf.Route
import pf.Session
import ../models/MissingRow as MissingRow
import ../models/Note as Note

Web := [].{
	routes : List(Route)
	routes = [
		Route.get("/session/flash", |_request| {
			Session.flash!("status", "Saved")?
			Ok(Response.json({}))
		}),
		Route.get("/session/put", |_request| {
			Session.put!("cart.items", [1.U64, 2.U64])?
			Ok(Response.json({}))
		}),
		Route.get("/session/forget", |_request| {
			Session.forget!("cart.items")?
			Ok(Response.json({}))
		}),
		Route.get("/session/read", |_request| {
			items : Try(List(U64), [NotFound])
			items = Session.get!("cart.items")
			wrong_type : Try(Str, [NotFound])
			wrong_type = Session.get!("cart.items")
			Ok(Response.json({ items: Nullable.from_try(items), wrong_type: Nullable.from_try(wrong_type), present: Session.has!("cart.items") }))
		}),
		Route.get("/page", |_request| Ok(Inertia.render("Page", { status: "from the page" }))),
		Route.get("/plain", |_request| Ok(Inertia.render("Plain", {}))),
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
