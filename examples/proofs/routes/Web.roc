import pf.Redirect
import pf.Route
import ../http/handlers/Links as Links
import ../http/handlers/Users as Users

Web := [].{
	routes : List(Route)
	routes = [
		Route.get("/users/{id}", Users.show!).name("users.show"),
		Route.get("/users/{id}/redirect", Users.redirect!),
		Route.get("/users", Users.store!),
		Route.get("/echo", Users.echo!),
		Route.get("/links", Links.show!),
		Route.get("/links/unknown", Links.unknown!),
		Route.get("/links/missing", Links.missing!),
		Route.get("/go", |_request| Ok(Redirect.to("/users/8"))),
	]
}
