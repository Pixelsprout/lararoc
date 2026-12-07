import pf.Laravel
import pf.Redirect
import pf.Route
import ../http/handlers/AuthenticatedSession as AuthenticatedSession
import ../http/handlers/Notes as Notes
import ../http/handlers/Register as Register

Web := [].{
	routes : List(Route)
	routes = [
		[
			# RedirectIfAuthenticated sends a user to `/`, because the app has no route named `home`.
			Route.get("/", |_request| Ok(Redirect.route("notes.index", {}))),
		],
		Route.group([RedirectIfAuthenticated], [
			Route.get("/register", Register.create!).name("register"),
			Route.post("/register", Register.store!),
			Route.get("/login", AuthenticatedSession.create!).name("login"),
			Route.post("/login", AuthenticatedSession.store!),
		]),
		Route.group([Authenticate], [
			Route.post("/logout", AuthenticatedSession.destroy!).name("logout"),
			Route.get("/notes", Notes.index!).name("notes.index"),
			Route.get("/notes/create", Notes.create!).name("notes.create"),
			Route.post("/notes", Notes.store!).name("notes.store"),
			Route.get("/notes/{note}", Notes.show!).name("notes.show"),
			Route.get("/notes/{note}/edit", Notes.edit!).name("notes.edit"),
			Route.put("/notes/{note}", Notes.update!).name("notes.update"),
			Route.delete("/notes/{note}", Notes.destroy!).name("notes.destroy"),
		]),
		[
			Route.fallback(|_request| Laravel.abort(404)).without_middleware(PreventRequestForgery),
		],
	].join()
}
