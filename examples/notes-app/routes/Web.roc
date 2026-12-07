import pf.Inertia
import pf.Laravel
import pf.Redirect
import pf.Route
import ../http/handlers/AuthenticatedSession as AuthenticatedSession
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
			# Placeholder pages. The notes slice replaces them.
			Route.get("/notes", |_request| Ok(Inertia.render("Notes/Index", {}))).name("notes.index"),
			Route.get("/notes/create", |_request| Ok(Inertia.render("Notes/Create", {}))).name("notes.create"),
		]),
		[
			Route.fallback(|_request| Laravel.abort(404)).without_middleware(PreventRequestForgery),
		],
	].join()
}
