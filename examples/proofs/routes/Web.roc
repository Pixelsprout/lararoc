import pf.DB
import pf.Inertia
import pf.Nullable
import pf.Redirect
import pf.Response
import pf.RocSignals
import pf.Route
import pf.Session
import ../http/handlers/Bindings as Bindings
import ../http/handlers/Forms as Forms
import ../http/handlers/InputTypes as InputTypes
import ../http/handlers/Items as Items
import ../http/handlers/Links as Links
import ../http/handlers/Logins as Logins
import ../http/handlers/Notes as Notes
import ../http/handlers/Policies as Policies
import ../http/handlers/Users as Users
import ../models/MissingRow as MissingRow
import ../models/Note as Note

Web := [].{
	routes : List(Route)
	routes = [
		[
			Route.get("/users/{id}", Users.show!).name("users.show"),
			Route.get("/users/{id}/redirect", Users.redirect!),
			Route.get("/users", Users.store!),
			Route.get("/echo", Users.echo!),
			Route.post("/echo", Users.echo!),
			Route.post("/bytes", |request| Ok(Response.bytes(request.bytes!()?, "application/octet-stream"))),
			Route.get("/links", Links.show!),
			Route.get("/links/unknown", Links.unknown!),
			Route.get("/links/missing", Links.missing!),
			Route.get("/go", |_request| Ok(Redirect.to("/users/8"))),
			Route.post("/items", Items.echo!),
			Route.post("/items/redirect", |_request| Ok(Redirect.to("/anything"))),
			Route.put("/items/{id}", Items.echo!),
			Route.patch("/items/{id}", Items.echo!),
			Route.delete("/items/{id}", Items.echo!),
			Route.any("/anything", Items.echo!),
			Route.post("/guarded", Items.echo!),
			Route.post("/open", Items.echo!).without_middleware(PreventRequestForgery),
			Route.get("/middleware/user", |_request| Ok(Response.json({}))),
			Route.get("/stamped", |_request| Ok(Response.json({ from: "handler" }))),
			Route.get("/peek", |_request| Ok(Response.json({}).header("X-From-Handler", "handler").header("X-Replaced", "by the handler"))),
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
			Route.get("/signals-page", |_| Ok(RocSignals.render("proof-v1"))),
			Route.get("/page", |_request| Ok(Inertia.render("Page", { status: "from the page" }))),
			Route.get("/plain", |_request| Ok(Inertia.render("Plain", {}))),
			Route.get("/flash/page", |_request| Ok(Inertia.render("Plain", {}).flash("toast", { type: "success", message: "Shown." }))),
			Route.post("/flash/redirect", |_request| Ok(Redirect.route("flash.target", {}).flash("toast", { type: "success", message: "Saved." }))),
			Route.get("/flash/target", |_request| Ok(Inertia.render("Plain", {}))).name("flash.target"),
			Route.get("/checks/items", |_request| Ok(Inertia.render("Plain", { items: ["a", "b", "c"] }))),
			Route.get("/checks/notes", |_request| Ok(Inertia.render("Plain", { note: { title: "Groceries" }, notes: { data: [{ id: 7.I64 }, { id: 3.I64 }] } }))),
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
			Route.get("/notes/create", Forms.create!),
			Route.post("/notes", Forms.store!),
			Route.post("/notes/unruled", Forms.unruled!),
			Route.post("/register", Forms.register!),
			Route.post("/numbers", Forms.numbers!),
			Route.get("/form/state", Forms.state!),
			Route.post("/input/notes", InputTypes.store!),
			Route.put("/input/notes/{note}", InputTypes.update!),
			Route.post("/input/drafts", InputTypes.draft!),
			Route.get("/notes/paged/{per_page}", Notes.paged!),
			Route.get("/notes/{note}", Notes.show!),
			Route.get("/things/{thing}", Notes.thing!),
			Route.get("/bound/twice/{note}", Bindings.twice!),
			Route.put("/bound/write/{note}", Bindings.write!),
			Route.put("/bound/rollback/{note}", Bindings.rollback!),
			Route.get("/note-or-404", |_request| {
				note = Note.find_or_fail!(1)?
				Ok(Response.json({ title: note.title() }))
			}),
			Route.get("/duplicate-note", |_request| {
				_ = Note.create!({ title: "taken", author: "ann" })?
				_ = Note.create!({ title: "taken", author: "bob" })?
				Ok(Response.json({}))
			}),
			Route.post("/logout", Logins.destroy!),
			Route.post("/auth/register", Logins.register!),
			Route.get("/auth/login-missing", Logins.login_missing!),
			Route.get("/auth/id", Logins.id!),
			Route.get("/auth/user", Logins.user!),
			Route.get("/auth/wrong-model", Logins.wrong_model!),
			Route.get("/policy/notes/{note}", Policies.show!),
			Route.put("/policy/notes/{note}", Policies.update!),
			Route.get("/policy/anyone/{note}", Policies.anyone!),
			Route.get("/policy/wrong-user/{note}", Policies.wrong_user!),
			Route.get("/welcome", |_request| Ok(Response.json({ page: "welcome" }))).name("welcome"),
			Route.get("/nested-transaction", |_request| {
				DB.transaction!(|| DB.transaction!(|| Ok(Response.json({}))))
			}),
		],
		Route.group([RedirectIfAuthenticated], [
			Route.get("/login", |_request| Ok(Response.json({ page: "login" }))).name("login"),
			Route.post("/login", Logins.store!),
			Route.get("/register", |_request| Ok(Response.json({ page: "register" }))),
		]),
		Route.group([Authenticate], [
			Route.get("/home", |_request| Ok(Response.json({ page: "home" }))).name("home"),
		]),
	].join()
}
