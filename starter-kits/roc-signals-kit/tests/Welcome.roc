import pf.Test

Welcome := [].{
	the_welcome_page_renders : Test
	the_welcome_page_renders = Test.new(
		"the welcome page loads Roc Signals",
		|{}| {
			_ = Test.get!("/").assert_ok!().assert_see!("/signals/bridge.mjs")
			Ok({})
		},
	)

	an_unknown_page_returns_404 : Test
	an_unknown_page_returns_404 = Test.new(
		"an unknown page returns 404",
		|{}| {
			_ = Test.get!("/nope").assert_status!(404)
			Ok({})
		},
	)
}
