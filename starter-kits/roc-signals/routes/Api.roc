import pf.Laravel
import pf.Response
import pf.Route

Api := [].{
	routes : List(Route)
	routes = [
		Route.get("/version", |_request| Ok(Response.json({ laravel: Laravel.version!() }))),
		Route.fallback(|_request| Laravel.abort(404)),
	]
}
