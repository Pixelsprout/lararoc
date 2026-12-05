import pf.Response
import pf.Route
import ../models/MissingRow as MissingRow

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
	]
}
