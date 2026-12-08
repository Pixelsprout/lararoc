import pf.Route
import ../http/handlers/Chirps

Api := [].{
	routes : List(Route)
	routes = [
		Route.get("/v1/chirps", Chirps.index!),
		Route.get("/v1/chirps/{chirp}", Chirps.show!),
	]
}
