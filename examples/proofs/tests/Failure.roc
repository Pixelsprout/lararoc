import pf.Test

Failure := [].{
	the_debug_page_shows_the_original_error : Test
	the_debug_page_shows_the_original_error = Test.new(
		"the debug page shows the original error",
		|{}| {
			_ = Test.get!("/framework-failure")
				.assert_status!(500)
				.assert_see!("no such table: missing_rows")
				.assert_see!("sqlx_core::error::Error")
				.assert_see!("error returned from database: (code: 1) no such table: missing_rows")
			Ok({})
		},
	).with_env("APP_DEBUG", "true")

	without_debug_a_failure_is_the_plain_500 : Test
	without_debug_a_failure_is_the_plain_500 = Test.new(
		"without debug a failure is the plain 500",
		|{}| {
			_ = Test.get!("/framework-failure")
				.assert_status!(500)
				.assert_see!("Server Error")
				.assert_dont_see!("missing_rows")
			Ok({})
		},
	).with_env("APP_DEBUG", "false")

	an_ignored_failure_does_not_fail_the_request : Test
	an_ignored_failure_does_not_fail_the_request = Test.new(
		"an ignored failure does not fail the request",
		|{}| {
			_ = Test.get!("/ignored-failures")
				.assert_ok!()
				.assert_json!({ ignored: 100.U64 })
			Ok({})
		},
	)

	ten_thousand_failing_requests_keep_no_failure : Test
	ten_thousand_failing_requests_keep_no_failure = Test.new(
		"ten thousand failing requests keep no failure",
		|{}| {
			for _ in List.repeat({}, 10000) {
				_ = Test.get!("/framework-failure").assert_status!(500)
			}
			Ok({})
		},
	).with_env("APP_DEBUG", "false")
}
