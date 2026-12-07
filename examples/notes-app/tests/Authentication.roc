import pf.Nullable
import pf.Test
import ../models/User as User

Authentication := [].{
	the_login_page_renders : Test
	the_login_page_renders = Test.new("the login page renders", |{}| {
		_ = Test.get!("/login").assert_inertia!(|page| page.component("Auth/Login"))
		Ok({})
	})

	a_user_logs_in : Test
	a_user_logs_in = Test.new("a user logs in", |{}| {
		user = User.factory().create!()?
		_ = Test.post("/login")
			.form({ email: user.email, password: "password" })
			.send!()
			.assert_redirect_to!("/notes")
			.assert_authenticated!()
		Ok({})
	})

	a_wrong_password_does_not_log_in : Test
	a_wrong_password_does_not_log_in = Test.new("a wrong password does not log in", |{}| {
		user = User.factory().create!()?
		_ = Test.post("/login")
			.from("/login")
			.form({ email: user.email, password: "wrong" })
			.send!()
			.assert_redirect_to!("/login")
			.assert_invalid!(["email"])
			.assert_guest!()
		Ok({})
	})

	login_returns_a_guest_to_the_page_they_asked_for : Test
	login_returns_a_guest_to_the_page_they_asked_for = Test.new("login returns a guest to the page they asked for", |{}| {
		user = User.factory().create!()?
		asked = Test.get!("/notes/create").assert_redirect_to!("/login")
		_ = Test.post("/login")
			.with_cookies_from(asked)
			.form({ email: user.email, password: "password" })
			.send!()
			.assert_redirect_to!("/notes/create")
		Ok({})
	})

	a_guest_is_sent_to_login : Test
	a_guest_is_sent_to_login = Test.new("a guest is sent to login", |{}| {
		_ = Test.get!("/notes").assert_redirect_to!("/login")
		Ok({})
	})

	a_user_is_sent_away_from_login : Test
	a_user_is_sent_away_from_login = Test.new("a user is sent away from login", |{}| {
		user = User.factory().create!()?
		_ = Test.request("/login").acting_as(user).send!().assert_redirect_to!("/")
		_ = Test.request("/register").acting_as(user).send!().assert_redirect_to!("/")
		Ok({})
	})

	a_user_logs_out : Test
	a_user_logs_out = Test.new("a user logs out", |{}| {
		user = User.factory().create!()?
		# An `acting_as` user is not in the session, so a logout needs a real login.
		logged_in = Test.post("/login").form({ email: user.email, password: "password" }).send!()
		_ = Test.post("/logout")
			.with_cookies_from(logged_in)
			.send!()
			.assert_redirect_to!("/")
			.assert_guest!()
		Ok({})
	})

	every_page_shares_the_logged_in_user : Test
	every_page_shares_the_logged_in_user = Test.new("every page shares the logged-in user", |{}| {
		user = User.factory().state(|fields| { ..fields, name: "Ada", email: "ada@example.com" }).create!()?
		_ = Test.request("/notes").header("X-Inertia", "true").acting_as(user).send!()
			.assert_inertia!(|page| page.component("Notes/Index").equals("auth.user", { id: user.id, name: "Ada", email: "ada@example.com" }))
		no_user : Nullable({ id : I64 })
		no_user = Null
		_ = Test.request("/login").header("X-Inertia", "true").send!()
			.assert_inertia!(|page| page.equals("auth.user", no_user))
		Ok({})
	})
}
