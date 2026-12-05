import pf.Laravel
import pf.Test

Api := [].{
	the_api_reports_laravels_version : Test
	the_api_reports_laravels_version = Test.new(
		"the api reports laravels version",
		|{}| {
			_ = Test.get!("/api/version")
				.assert_ok!()
				.assert_json!({ laravel: Laravel.version!() })
			Ok({})
		},
	)
}
