import pf.Test

Sections := [].{
	the_app_section_comes_from_the_framework : Test
	the_app_section_comes_from_the_framework = Test.new("the app section comes from the framework", |{}| {
		_ = Test.get!("/api/app").assert_ok!().assert_json!({ env: "testing", debug: Bool.True })
		Ok({})
	})

	an_app_section_reads_the_env : Test
	an_app_section_reads_the_env = Test.new("an app section reads the env", |{}| {
		_ = Test.get!("/api/greeting").assert_ok!().assert_json!({ text: "hello" })
		Ok({})
	})

	a_missing_required_variable_returns_500 : Test
	a_missing_required_variable_returns_500 = Test.new("a missing required variable returns 500", |{}| {
		_ = Test.get!("/api/required").assert_status!(500)
		Ok({})
	})
}
