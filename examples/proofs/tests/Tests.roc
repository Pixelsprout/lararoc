import pf.Test
import Routes

Tests := [].{
	all : List(Test)
	all = [
		Routes.a_named_route_builds_a_url,
		Routes.an_unknown_name_is_a_framework_failure,
		Routes.a_missing_parameter_is_a_framework_failure,
		Routes.redirect_route_returns_a_redirect,
		Routes.redirect_to_returns_a_redirect,
		Routes.status_and_header_reach_the_response,
		Routes.the_request_reads_a_route_parameter,
		Routes.the_request_reads_input_and_headers,
	]
}
