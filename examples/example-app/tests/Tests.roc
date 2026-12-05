import pf.Test
import Api
import Welcome

Tests := [].{
	all : List(Test)
	all = [
		Api.the_api_reports_laravels_version,
		Welcome.the_welcome_page_renders,
	]
}
