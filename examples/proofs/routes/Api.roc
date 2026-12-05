import pf.Config
import pf.Response
import pf.Route
import ../config/Proofs as Proofs

Api := [].{
	routes : List(Route)
	routes = [
		Route.get("/app", |_request| {
			section = Config.app!()
			Ok(Response.json({ name: section.name, env: section.env, debug: section.debug, url: section.url }))
		}),
		Route.get("/greeting", |_request| Ok(Response.json(Config.get!(Proofs.greeting)))),
		Route.get("/required", |_request| Ok(Response.json(Config.get!(Proofs.required)?))),
	]
}
