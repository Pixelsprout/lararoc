import pf.Test
import Events
import Factories
import Sections

Tests := [].{
	all : List(Test)
	all = [
		Events.dispatch_runs_the_listeners_in_order,
		Events.an_err_stops_the_later_listeners_and_is_the_result,
		Events.a_listener_joins_the_transaction_of_its_dispatcher,
		Factories.count_creates_a_list,
		Factories.the_next_test_sees_no_row,
		Sections.the_app_section_comes_from_the_framework,
		Sections.an_app_section_reads_the_env,
		Sections.a_missing_required_variable_returns_500,
	]
}
