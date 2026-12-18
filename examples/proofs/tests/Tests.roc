import pf.Test
import Bindings
import DatabaseAssertions
import Events
import Factories
import Fakes
import Failure
import Input
import InputTypes
import Logins
import PageChecks
import PageFlash
import Pages
import Policies
import Queries
import Reads
import Requests
import ResponseAssertions
import RouteMiddleware
import Routes
import Sections
import Sessions
import Validation

Tests := [].{
	all : List(Test)
	all = [
		Test.new("middleware and handler read the same binary body", |_| {
			_ = Test.post("/bytes").bytes([0, 255, 128]).send!().assert_ok!().assert_header!("Content-Type", "application/octet-stream").assert_header!("X-Length", "3").assert_bytes!([0, 255, 128])
			_ = Test.post("/bytes").bytes(List.repeat(255.U8, 2097153)).send!().assert_status!(413)
			_ = Test.post("/bytes").bytes([]).send!().assert_ok!().assert_header!("X-Length", "0").assert_bytes!([])
			Ok({})
		}),
		Bindings.the_route_parameter_finds_the_model,
		Bindings.a_key_that_is_not_an_integer_gives_404,
		Bindings.a_key_with_no_row_gives_404,
		Bindings.a_route_without_the_parameter_is_a_framework_failure,
		Bindings.each_request_finds_its_model_once,
		Bindings.a_model_call_after_a_write_finds_the_new_row,
		Bindings.a_model_call_after_a_rollback_finds_the_old_row,
		Events.dispatch_runs_the_listeners_in_order,
		Events.an_err_stops_the_later_listeners_and_is_the_result,
		Events.a_listener_joins_the_transaction_of_its_dispatcher,
		Factories.count_creates_a_list,
		Factories.the_next_test_sees_no_row,
		Fakes.a_sentence_has_4_to_10_words,
		Fakes.a_paragraph_has_3_to_6_sentences,
		Failure.the_debug_page_shows_the_original_error,
		Failure.without_debug_a_failure_is_the_plain_500,
		Failure.an_ignored_failure_does_not_fail_the_request,
		Failure.ten_thousand_failing_requests_keep_no_failure,
		Reads.find_returns_a_found_row,
		Reads.find_returns_not_found_inside_ok,
		Reads.find_or_fail_aborts_with_404,
		Reads.find_or_fail_returns_the_row,
		Reads.first_where_matches_every_field,
		Reads.a_unique_violation_is_a_framework_failure,
		Reads.an_err_from_the_body_leaves_no_row,
		Reads.an_ok_from_the_body_keeps_its_rows,
		Reads.a_read_in_the_body_sees_the_insert,
		Reads.a_failure_in_the_body_rolls_back,
		Reads.a_nested_transaction_is_a_framework_failure,
		Reads.find_or_fail_in_a_route_returns_404,
		Reads.a_unique_violation_shows_the_original_error,
		Reads.a_nested_transaction_shows_its_failure,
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
		Input.a_form_body_comes_before_the_query,
		Input.a_json_body_gives_scalars_as_text,
		Input.the_query_answers_what_the_body_lacks,
		Input.a_form_field_is_trimmed,
		Input.an_empty_form_field_is_missing,
		Input.a_json_field_is_trimmed,
		Input.a_password_keeps_its_spaces,
		Input.a_query_value_is_trimmed,
		Input.a_body_over_the_limit_is_413,
		Input.a_malformed_json_body_is_400,
		Routes.each_method_registers_its_route,
		Routes.the_forgery_check_refuses_a_cross_site_post,
		Routes.without_middleware_skips_the_forgery_check,
		Routes.a_middleware_changes_the_downstream_response,
		Routes.a_middleware_reads_the_downstream_headers,
		Sessions.a_flashed_value_reaches_the_next_page,
		Sessions.a_page_prop_wins_over_a_shared_prop,
		Sessions.a_put_value_lasts_and_forget_removes_it,
		Sessions.a_request_with_no_session_reads_nothing,
		Sessions.a_write_with_no_session_is_a_framework_failure,
		Sessions.inertia_render_outside_the_web_group_is_a_500,
		Validation.an_empty_title_redirects_back,
		Validation.a_long_title_fails_on_title,
		Validation.the_next_inertia_page_has_the_errors_prop,
		Validation.a_json_request_gets_422,
		Validation.a_taken_email_fails_unique,
		Validation.a_password_without_its_confirmation_fails,
		Validation.an_empty_nullable_field_reads_as_null,
		Validation.a_form_field_with_no_rule_is_a_framework_failure,
		Validation.a_form_reads_integer_and_bool_fields,
		RouteMiddleware.authenticate_sends_a_guest_to_the_login_route,
		RouteMiddleware.authenticate_gives_a_json_guest_401,
		RouteMiddleware.authenticate_lets_a_user_through,
		RouteMiddleware.redirect_if_authenticated_sends_a_user_to_the_home_route,
		RouteMiddleware.redirect_if_authenticated_sends_a_user_on_the_login_route_home,
		RouteMiddleware.redirect_if_authenticated_lets_a_guest_through,
		RouteMiddleware.authenticate_token_gives_a_request_without_a_token_401,
		RouteMiddleware.authenticate_token_gives_an_unknown_token_401,
		RouteMiddleware.authenticate_token_gives_a_token_of_a_missing_user_401,
		RouteMiddleware.authenticate_token_gives_the_handler_the_user_of_the_token,
		PageChecks.has_count_counts_the_items,
		PageChecks.equals_reads_a_dotted_path,
		PageFlash.a_render_shows_its_page_flash,
		PageFlash.a_redirect_carries_its_page_flash_to_the_next_page,
		PageFlash.the_page_flash_lasts_for_one_page,
		PageFlash.a_page_flash_without_the_inertia_middleware_is_a_500,
		Requests.put_and_delete_reach_their_routes,
		Requests.a_form_reaches_the_handler,
		Requests.a_json_record_with_an_empty_title_gets_422,
		Requests.the_last_body_wins,
		Requests.from_sets_the_page_that_a_redirect_goes_back_to,
		Requests.follow_redirects_returns_the_final_get,
		Logins.a_right_password_logs_the_user_in,
		Logins.a_wrong_password_redirects_back_with_an_error_on_email,
		Logins.login_logs_in_a_new_user,
		Logins.login_with_no_row_is_a_framework_failure,
		Logins.logout_leaves_a_guest,
		Logins.id_gives_a_json_guest_401,
		Logins.user_gives_guest_and_the_full_model,
		Logins.user_with_a_model_of_another_table_fails,
		Logins.acting_as_is_the_logged_in_user,
		Logins.intended_goes_to_the_kept_page,
		Logins.intended_without_a_kept_page_goes_to_the_named_route,
		Logins.the_share_reads_the_logged_in_user,
		Logins.an_app_middleware_reads_the_logged_in_user,
		Logins.an_auth_effect_outside_a_request_fails,
		ResponseAssertions.assert_invalid_reads_the_session_errors,
		ResponseAssertions.assert_invalid_reads_the_json_errors,
		ResponseAssertions.assert_session_has_input_reads_the_old_input,
		ResponseAssertions.a_login_is_authenticated_and_a_logout_is_a_guest,
	].concat(Queries.all).concat(DatabaseAssertions.all).concat(Pages.all).concat(Policies.all).concat(InputTypes.all)
}
