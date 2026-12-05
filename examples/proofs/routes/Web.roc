import pf.Inertia
import pf.Nullable
import pf.Response
import pf.Route
import pf.Session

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
	]
}
