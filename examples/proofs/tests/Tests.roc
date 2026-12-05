import pf.Test
import Sections
import Sessions

Tests := [].{
	all : List(Test)
	all = [
		Sections.the_app_section_comes_from_the_framework,
		Sections.an_app_section_reads_the_env,
		Sections.a_missing_required_variable_returns_500,
		Sessions.a_flashed_value_reaches_the_next_page,
		Sessions.a_page_prop_wins_over_a_shared_prop,
		Sessions.a_put_value_lasts_and_forget_removes_it,
		Sessions.a_request_with_no_session_reads_nothing,
		Sessions.a_write_with_no_session_is_a_framework_failure,
		Sessions.inertia_render_outside_the_web_group_is_a_500,
	]
}
