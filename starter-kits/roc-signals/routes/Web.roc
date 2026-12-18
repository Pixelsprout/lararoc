import pf.RocSignals
import pf.Laravel
import pf.Route
import ../http/handlers/Welcome as Welcome

Web := [].{
	routes : List(Route)
	routes = [
		Route.get("/", Welcome.show!),
		Route.fallback(|_request| Laravel.abort(404)).without_middleware(PreventRequestForgery),
	].concat(RocSignals.assets)
}
