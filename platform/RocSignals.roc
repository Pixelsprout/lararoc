import Request
import Response
import Route

RocSignals := [].{
	Page :: { response : Response }.{
		to_response : Page -> Response
		to_response = |page| page.response
	}

	render : Str -> Page
	render = |version| {
		html =
			\\<!doctype html>
			\\<html lang="en">
			\\<meta charset="utf-8">
			\\<meta name="viewport" content="width=device-width, initial-scale=1">
			\\<title>Roc Signals</title>
			\\<link rel="stylesheet" href="/signals/signals.css">
			\\<p role="status" id="status">Loading…</p>
			\\<div id="app" inert data-version="${escape(version)}"></div>
			\\<script type="module" src="/signals/bridge.mjs"></script>
			\\</html>
		{ response: Response.text(html).header("Content-Type", "text/html; charset=utf-8").header("Cache-Control", "private, no-store") }
	}

	check : Request, Str -> Try({}, Response)
	check = |request, version| {
		if request.header("X-Roc-Signals") == Ok(version) {
			Ok({})
		} else {
			Err(Response.json({ error: "Reload the page" }).status(409))
		}
	}

	assets : List(Route)
	assets = [
		Route.get("/signals/{asset}", |request| Ok(Response.asset(request.path()))).without_middleware(StartSession).without_middleware(PreventRequestForgery),
		Route.get("/signals/fonts/{asset}", |request| Ok(Response.asset(request.path()))).without_middleware(StartSession).without_middleware(PreventRequestForgery),
	]
}

escape : Str -> Str
escape = |text| {
	amp = Str.join_with(text.split_on("&"), "&amp;")
	quotes = Str.join_with(amp.split_on("\""), "&quot;")
	Str.join_with(quotes.split_on("<"), "&lt;")
}

expect RocSignals.render("a\"b").to_response().find_header("Cache-Control") == Ok("private, no-store")
