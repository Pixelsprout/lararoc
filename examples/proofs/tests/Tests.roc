import pf.Test
import Events
import Factories
import Failure
import Routes
import Sections
import Sessions

Tests := [].{
	all : List(Test)
	all = [
		Events.dispatch_runs_the_listeners_in_order,
		Events.an_err_stops_the_later_listeners_and_is_the_result,
		Events.a_listener_joins_the_transaction_of_its_dispatcher,
		Factories.count_creates_a_list,
		Factories.the_next_test_sees_no_row,
		Failure.the_debug_page_shows_the_original_error,
		Failure.without_debug_a_failure_is_the_plain_500,
		Failure.an_ignored_failure_does_not_fail_the_request,
		Failure.ten_thousand_failing_requests_keep_no_failure,
		Sections.the_app_section_comes_from_the_framework,
		Sections.an_app_section_reads_the_env,
		Sections.a_missing_required_variable_returns_500,
		Routes.a_named_route_builds_a_url,
		Routes.an_unknown_name_is_a_framework_failure,
		Routes.a_missing_parameter_is_a_framework_failure,
		Routes.redirect_route_returns_a_redirect,
		Routes.redirect_to_returns_a_redirect,
		Routes.status_and_header_reach_the_response,
		Routes.the_request_reads_a_route_parameter,
		Routes.the_request_reads_input_and_headers,
		Routes.each_method_registers_its_route,
		Routes.the_forgery_check_refuses_a_cross_site_post,
		Routes.without_middleware_skips_the_forgery_check,
		Routes.a_middleware_changes_the_downstream_response,
		Sessions.a_flashed_value_reaches_the_next_page,
		Sessions.a_page_prop_wins_over_a_shared_prop,
		Sessions.a_put_value_lasts_and_forget_removes_it,
		Sessions.a_request_with_no_session_reads_nothing,
		Sessions.a_write_with_no_session_is_a_framework_failure,
		Sessions.inertia_render_outside_the_web_group_is_a_500,
	]
}
