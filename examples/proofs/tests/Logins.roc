import pf.Auth
import pf.Hash
import pf.Laravel
import pf.Nullable
import pf.Test
import pf.TestResponse
import ../models/User as User

Logins := [].{
	a_right_password_logs_the_user_in : Test
	a_right_password_logs_the_user_in = Test.new("Auth.attempt! with the right password logs the user in", |{}| {
		_ = ann!()?
		logged_in = Test.post("/login").form({ email: "ann@example.com", password: "secret-pass" }).send!()
			.assert_redirect_to!("/welcome")
		_ = Test.request("/auth/user").with_cookies_from(logged_in).send!().assert_json!({ guest: Bool.False, name: "Ann" })
		Ok({})
	})

	a_wrong_password_redirects_back_with_an_error_on_email : Test
	a_wrong_password_redirects_back_with_an_error_on_email = Test.new("Auth.attempt! with a wrong password redirects back with an error on email", |{}| {
		_ = ann!()?
		back = Test.post("/login").from("/login").form({ email: "ann@example.com", password: "wrong-pass" }).send!()
			.assert_redirect_to!("/login")
		_ = Test.request("/form/state").with_cookies_from(back).send!()
			.assert_json!({ email_errors: ["These credentials do not match our records."] })
		_ = Test.request("/auth/user").with_cookies_from(back).send!().assert_json!({ guest: Bool.True })
		Ok({})
	})

	login_logs_in_a_new_user : Test
	login_logs_in_a_new_user = Test.new("Auth.login! after User.create! logs the new user in", |{}| {
		registered = Test.post("/auth/register").form({ name: "Bo", email: "bo@example.com", password: "secret-pass" }).send!()
			.assert_ok!()
		_ = Test.request("/auth/user").with_cookies_from(registered).send!().assert_json!({ guest: Bool.False, name: "Bo" })
		Ok({})
	})

	login_with_no_row_is_a_framework_failure : Test
	login_with_no_row_is_a_framework_failure = Test.new("Auth.login! with an id that has no row is a framework failure", |{}| {
		_ = Test.get!("/auth/login-missing").assert_status!(500).assert_see!("no user with the id 4242")
		Ok({})
	})

	logout_leaves_a_guest : Test
	logout_leaves_a_guest = Test.new("Auth.logout! leaves a guest", |{}| {
		logged_in = log_in_ann!()?
		logged_out = Test.post("/logout").with_cookies_from(logged_in).send!().assert_ok!()
		_ = Test.request("/auth/user").with_cookies_from(logged_out).send!().assert_json!({ guest: Bool.True })
		Ok({})
	})

	id_gives_a_json_guest_401 : Test
	id_gives_a_json_guest_401 = Test.new("Auth.id! for a guest on a route without Authenticate gives a JSON request 401", |{}| {
		_ = Test.request("/auth/id").header("Accept", "application/json").send!()
			.assert_status!(401)
			.assert_json!({ message: "Unauthenticated." })
		_ = Test.get!("/auth/id").assert_redirect_to!("/login")
		Ok({})
	})

	user_gives_guest_and_the_full_model : Test
	user_gives_guest_and_the_full_model = Test.new("Auth.user! returns Guest for a guest and the full model for a user", |{}| {
		user = ann!()?
		_ = Test.get!("/auth/user").assert_ok!().assert_json!({ guest: Bool.True })
		_ = Test.request("/auth/user").acting_as(user).send!().assert_json!({ guest: Bool.False, id: user.id, name: "Ann" })
		Ok({})
	})

	user_with_a_model_of_another_table_fails : Test
	user_with_a_model_of_another_table_fails = Test.new("Auth.user! with a model of another table is a framework failure", |{}| {
		user = ann!()?
		_ = Test.request("/auth/wrong-model").acting_as(user).send!().assert_status!(500).assert_see!("the guard table is users")
		_ = Test.get!("/auth/wrong-model").assert_status!(500).assert_see!("the guard table is users")
		Ok({})
	})

	acting_as_is_the_logged_in_user : Test
	acting_as_is_the_logged_in_user = Test.new("an acting_as user is the logged-in user for Auth.id! and Auth.user!", |{}| {
		user = ann!()?
		_ = Test.request("/auth/id").acting_as(user).send!().assert_ok!().assert_json!({ id: user.id })
		_ = Test.request("/auth/user").acting_as(user).send!().assert_json!({ guest: Bool.False, id: user.id })
		Ok({})
	})

	intended_goes_to_the_kept_page : Test
	intended_goes_to_the_kept_page = Test.new("Redirect.intended goes to the page that Authenticate kept", |{}| {
		_ = ann!()?
		rejected = Test.get!("/home").assert_redirect_to!("/login")
		_ = Test.post("/login").with_cookies_from(rejected).form({ email: "ann@example.com", password: "secret-pass" }).send!()
			.assert_redirect_to!("/home")
		Ok({})
	})

	intended_without_a_kept_page_goes_to_the_named_route : Test
	intended_without_a_kept_page_goes_to_the_named_route = Test.new("Redirect.intended with no kept page goes to the named route", |{}| {
		_ = ann!()?
		_ = Test.post("/login").form({ email: "ann@example.com", password: "secret-pass" }).send!().assert_redirect_to!("/welcome")
		Ok({})
	})

	the_share_reads_the_logged_in_user : Test
	the_share_reads_the_logged_in_user = Test.new("the Inertia share reads the logged-in user with Auth.user!", |{}| {
		user = ann!()?
		no_user : Nullable({ id : I64, name : Str })
		no_user = Null
		_ = Test.request("/plain").header("X-Inertia", "true").send!()
			.assert_ok!()
			.assert_inertia!(|page| page.equals("auth.user", no_user))
		_ = Test.request("/plain").header("X-Inertia", "true").acting_as(user).send!()
			.assert_ok!()
			.assert_inertia!(|page| page.equals("auth.user", { id: user.id, name: "Ann" }))
		logged_in = log_in_ann_again!()
		_ = Test.request("/plain").header("X-Inertia", "true").with_cookies_from(logged_in).send!()
			.assert_inertia!(|page| page.equals("auth.user.name", "Ann"))
		Ok({})
	})

	an_app_middleware_reads_the_logged_in_user : Test
	an_app_middleware_reads_the_logged_in_user = Test.new("an app middleware reads the logged-in user with Auth.user! and Auth.id!", |{}| {
		user = ann!()?
		_ = Test.get!("/middleware/user").assert_ok!().assert_header!("X-User", "guest").assert_header!("X-User-Id", "none")
		_ = Test.request("/middleware/user").acting_as(user).send!()
			.assert_ok!()
			.assert_header!("X-User", "Ann")
			.assert_header!("X-User-Id", user.id.to_str())
		Ok({})
	})

	an_auth_effect_outside_a_request_fails : Test
	an_auth_effect_outside_a_request_fails = Test.new("an auth effect outside a request is a framework failure", |{}| {
		match Auth.id!() {
			Err(Framework(_)) => Ok({})
			_ => Err(Abort(599))
		}
	})
}

ann! : () => Try(User, Laravel.Error)
ann! = || User.create!({ name: "Ann", email: "ann@example.com", email_verified_at: Null, password: Hash.make!("secret-pass")? })

log_in_ann! : () => Try(TestResponse, Laravel.Error)
log_in_ann! = || {
	_ = ann!()?
	Ok(Test.post("/login").form({ email: "ann@example.com", password: "secret-pass" }).send!().assert_redirect_to!("/welcome"))
}

log_in_ann_again! : () => TestResponse
log_in_ann_again! = || Test.post("/login").form({ email: "ann@example.com", password: "secret-pass" }).send!().assert_redirect_to!("/welcome")
