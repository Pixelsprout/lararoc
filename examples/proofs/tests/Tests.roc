import pf.Test
import Sections

Tests := [].{
	all : List(Test)
	all = [
		Sections.the_app_section_comes_from_the_framework,
		Sections.an_app_section_reads_the_env,
		Sections.a_missing_required_variable_returns_500,
	]
}
