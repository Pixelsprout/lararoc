import pf.Nullable
import pf.Test

Sessions := [].{
	a_flashed_value_reaches_the_next_page : Test
	a_flashed_value_reaches_the_next_page = Test.new("a flashed value reaches the next page", |{}| {
		flashed = Test.get!("/session/flash").assert_ok!()
		_ = Test.request("/plain").header("X-Inertia", "true").with_cookies_from(flashed).send!()
			.assert_ok!()
			.assert_json!({ component: "Plain", props: { status: "Saved", shared: "yes" } })
		Ok({})
	})

	a_page_prop_wins_over_a_shared_prop : Test
	a_page_prop_wins_over_a_shared_prop = Test.new("a page prop wins over a shared prop", |{}| {
		_ = Test.request("/page").header("X-Inertia", "true").send!()
			.assert_ok!()
			.assert_json!({ props: { status: "from the page", shared: "yes" } })
		Ok({})
	})

	a_put_value_lasts_and_forget_removes_it : Test
	a_put_value_lasts_and_forget_removes_it = Test.new("a put value lasts and forget removes it", |{}| {
		no_type : Nullable(Str)
		no_type = Null
		put = Test.get!("/session/put").assert_ok!()
		read = Test.request("/session/read").with_cookies_from(put).send!()
			.assert_json!({ items: [1.U64, 2.U64], wrong_type: no_type, present: Bool.True })
		forgot = Test.request("/session/forget").with_cookies_from(read).send!().assert_ok!()
		no_items : Nullable(List(U64))
		no_items = Null
		_ = Test.request("/session/read").with_cookies_from(forgot).send!()
			.assert_json!({ items: no_items, present: Bool.False })
		Ok({})
	})

	a_request_with_no_session_reads_nothing : Test
	a_request_with_no_session_reads_nothing = Test.new("a request with no session reads nothing", |{}| {
		none : Nullable(Str)
		none = Null
		_ = Test.get!("/api/session/read").assert_ok!().assert_json!({ status: none, present: Bool.False })
		Ok({})
	})

	a_write_with_no_session_is_a_framework_failure : Test
	a_write_with_no_session_is_a_framework_failure = Test.new("a write with no session is a framework failure", |{}| {
		_ = Test.get!("/api/session/put").assert_status!(500)
		Ok({})
	})

	inertia_render_outside_the_web_group_is_a_500 : Test
	inertia_render_outside_the_web_group_is_a_500 = Test.new("inertia render outside the web group is a 500", |{}| {
		_ = Test.get!("/api/page").assert_status!(500)
		Ok({})
	})
}
