import Response

## Only `render` so far.
Inertia := [].{
	render : Str, props -> Response where [props.Json.Encodable([])]
	render = |component, props| Response.InertiaPage({ component, props: Json.to_str(props) })
}
