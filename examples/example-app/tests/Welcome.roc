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
}
