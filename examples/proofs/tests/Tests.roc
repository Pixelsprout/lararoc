import pf.Test
import Factories
import Sections

Tests := [].{
	all : List(Test)
	all = [
		Factories.count_creates_a_list,
		Factories.the_next_test_sees_no_row,
		Sections.the_app_section_comes_from_the_framework,
		Sections.an_app_section_reads_the_env,
		Sections.a_missing_required_variable_returns_500,
	]
}
