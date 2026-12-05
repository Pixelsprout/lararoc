import pf.Laravel
import pf.Request
import pf.Response

Items := [].{
	## Answers with the method and the id parameter, if any.
	echo! : Request => Try(Response, Laravel.Error)
	echo! = |request| {
		id = request.route("id") ?? "-"
		Ok(Response.text("${request.method()} ${id}"))
	}
}
