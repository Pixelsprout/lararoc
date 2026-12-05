import Response

## Only `render` so far.
Inertia := [].{
	render : Str, props -> Response where [props.Json.Encodable([])]
	render = |component, props| Response.inertia(component, Json.to_str(props))
}
