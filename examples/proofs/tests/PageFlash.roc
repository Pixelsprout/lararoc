import pf.Test

PageFlash := [].{
	a_render_shows_its_page_flash : Test
	a_render_shows_its_page_flash = Test.new("a render shows its page flash", |{}| {
		_ = Test.request("/flash/page").header("X-Inertia", "true").send!()
			.assert_ok!()
			.assert_json!({ component: "Plain", flash: { toast: { type: "success", message: "Shown." } } })
		Ok({})
	})

	## The exact props text shows that the toast is not a prop.
	a_redirect_carries_its_page_flash_to_the_next_page : Test
	a_redirect_carries_its_page_flash_to_the_next_page = Test.new("a redirect carries its page flash to the next page", |{}| {
		saved = Test.request("/flash/redirect").method("POST").send!().assert_redirect_to!("/flash/target")
		_ = Test.request("/flash/target").header("X-Inertia", "true").with_cookies_from(saved).send!()
			.assert_ok!()
			.assert_json!({ flash: { toast: { type: "success", message: "Saved." } } })
			.assert_see!("\"props\":{\"errors\":{},\"shared\":\"yes\",\"status\":null,\"head\":[\"<title data-inertia=\\\"title\\\">Laravel</title>\"]},\"url\"")
		Ok({})
	})

	the_page_flash_lasts_for_one_page : Test
	the_page_flash_lasts_for_one_page = Test.new("the page flash lasts for one page", |{}| {
		saved = Test.request("/flash/redirect").method("POST").send!()
		toast_page = Test.request("/flash/target").header("X-Inertia", "true").with_cookies_from(saved).send!().assert_see!("Saved.")
		_ = Test.request("/flash/target").header("X-Inertia", "true").with_cookies_from(toast_page).send!()
			.assert_ok!()
			.assert_dont_see!("toast")
		Ok({})
	})

	a_page_flash_without_the_inertia_middleware_is_a_500 : Test
	a_page_flash_without_the_inertia_middleware_is_a_500 = Test.new("a page flash without the inertia middleware is a 500", |{}| {
		_ = Test.get!("/api/flash").assert_status!(500)
		Ok({})
	})
}
