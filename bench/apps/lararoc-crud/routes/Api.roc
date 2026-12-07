import pf.Route
import ../http/handlers/Bench

Api := [].{
	routes : List(Route)
	routes = [
		Route.get("/bench/posts", Bench.posts!),
	]
}
