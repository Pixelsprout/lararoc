import pf.Test
import Api
import Welcome

Tests := [].{
	all : List(Test)
	all = [
		Api.the_api_reports_laravels_version,
		Api.the_health_route_answers,
		Welcome.the_welcome_page_renders,
		Welcome.every_page_shares_the_app_name_and_status,
		Welcome.an_unknown_page_renders_the_error_page,
	]
}
