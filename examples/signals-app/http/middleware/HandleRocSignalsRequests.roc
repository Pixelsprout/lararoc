import pf.Middleware
import pf.RocSignals

HandleRocSignalsRequests := [].{
	version : Str
	version = "kanban-v1"

	middleware : Middleware
	middleware = Middleware.new(
		|request, next| {
			if request.path() != "/board" {
				return Ok(next.run!(request))
			}
			response = match RocSignals.check(request, version) {
				Ok({}) => next.run!(request)
				Err(problem) => problem
			}
			Ok(response.header("Cache-Control", "private, no-store").header("X-Roc-Signals", version))
		},
	)
}
