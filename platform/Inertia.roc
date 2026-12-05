import Laravel
import Middleware
import Request
import Response

Inertia := [].{
	render : Str, props -> Response where [props.Json.Encodable([])]
	render = |component, props| Response.InertiaPage({ component, props: Json.to_str(props) })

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
