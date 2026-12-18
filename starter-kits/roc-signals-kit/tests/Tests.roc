import pf.Test
import Api
import Welcome

Tests := [].{
	all : List(Test)
	all = [
		Api.the_api_reports_laravels_version,
		Api.the_health_route_answers,
		Welcome.the_welcome_page_renders,
		Welcome.an_unknown_page_returns_404,
	]
}
