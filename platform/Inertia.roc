import Laravel
import Middleware
import Request
import Response

Inertia := [].{
	## The outcome of a handler that renders a page. It holds the response, so the header and
	## page flash rules stay in `Response`.
	Page :: { response : Response }.{
		status : Page, U16 -> Page
		status = |page, code| { response: page.response.status(code) }

		header : Page, Str, Str -> Page
		header = |page, name, value| { response: page.response.header(name, value) }

		flash : Page, Str, a -> Page where [a.Json.Encodable([])]
		flash = |page, key, value| { response: page.response.flash(key, value) }

		to_response : Page -> Response
		to_response = |page| page.response
	}

	render : Str, props -> Page where [props.Json.Encodable([])]
	render = |component, props| { response: Response.inertia(component, Json.to_str(props)) }

	## `error_page` names the page component for an HTTP error. Empty means the framework error views.
	Options(props) : { share! : Request => Try(props, Laravel.Error), error_page : Str }

	middleware : Options(props) -> Middleware where [props.Json.Encodable([])]
	middleware = |{ share!, error_page }| Middleware.Share({
		share!: |request| {
			props = share!(request)?
			Ok(Json.to_str(props))
		},
		error_page,
	})
}

expect {
	response = Inertia.render("Notes/Show", { id: 7.I64 }).status(201).flash("toast", "Saved.").to_response()
	response.status == 201
		and response.body == InertiaPage({ component: "Notes/Show", props: "{\"id\":7}" })
		and response.page_flash == [{ key: "toast", value: "\"Saved.\"" }]
}
