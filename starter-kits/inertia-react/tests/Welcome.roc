import pf.Nullable
import pf.Test

Welcome := [].{
	the_welcome_page_renders : Test
	the_welcome_page_renders = Test.new(
		"the welcome page renders",
		|{}| {
			_ = Test.get!("/").assert_ok!()
			Ok({})
		},
	)

	every_page_shares_the_app_name_and_status : Test
	every_page_shares_the_app_name_and_status = Test.new(
		"every page shares the app name and status",
		|{}| {
			status : Nullable(Str)
			status = Null
			_ = Test.request("/").header("X-Inertia", "true").send!()
				.assert_ok!()
				.assert_json!({ component: "Welcome", props: { name: "Laravel", status } })
			Ok({})
		},
	)

	an_unknown_page_renders_the_error_page : Test
	an_unknown_page_renders_the_error_page = Test.new(
		"an unknown page renders the error page",
		|{}| {
			_ = Test.request("/nope").header("X-Inertia", "true").send!()
				.assert_status!(404)
				.assert_json!({ component: "Error", props: { name: "Laravel", error: { status: 404.U16 } } })
			Ok({})
		},
	)
}
