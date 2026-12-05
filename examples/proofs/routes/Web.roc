import pf.Redirect
import pf.Response
import pf.Route
import ../http/handlers/Links as Links
import ../http/handlers/Users as Users
import ../models/MissingRow as MissingRow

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
	]
}
