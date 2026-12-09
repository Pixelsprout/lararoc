import pf.Test
import ../models/ApiToken as ApiToken
import ../models/User as User

RouteMiddleware := [].{
	authenticate_sends_a_guest_to_the_login_route : Test
	authenticate_sends_a_guest_to_the_login_route = Test.new("Authenticate sends a guest to the login route", |{}| {
		_ = Test.get!("/home").assert_redirect_to!("/login")
		Ok({})
	})

	authenticate_gives_a_json_guest_401 : Test
	authenticate_gives_a_json_guest_401 = Test.new("Authenticate gives a JSON guest 401", |{}| {
		_ = Test.request("/home").header("Accept", "application/json").send!().assert_status!(401)
		Ok({})
	})

	authenticate_lets_a_user_through : Test
	authenticate_lets_a_user_through = Test.new("Authenticate lets a user through", |{}| {
		user = User.factory().create!()?
		_ = Test.request("/home").acting_as(user).send!().assert_ok!().assert_json!({ page: "home" })
		Ok({})
	})

	redirect_if_authenticated_sends_a_user_to_the_home_route : Test
	redirect_if_authenticated_sends_a_user_to_the_home_route = Test.new("RedirectIfAuthenticated sends a user to the home route", |{}| {
		user = User.factory().create!()?
		_ = Test.request("/register").acting_as(user).send!().assert_redirect_to!("/home")
		Ok({})
	})

	redirect_if_authenticated_sends_a_user_on_the_login_route_home : Test
	redirect_if_authenticated_sends_a_user_on_the_login_route_home = Test.new("RedirectIfAuthenticated sends a user on the login route to the home route", |{}| {
		user = User.factory().create!()?
		_ = Test.request("/login").acting_as(user).send!().assert_redirect_to!("/home")
		Ok({})
	})

	redirect_if_authenticated_lets_a_guest_through : Test
	redirect_if_authenticated_lets_a_guest_through = Test.new("RedirectIfAuthenticated lets a guest through", |{}| {
		_ = Test.get!("/login").assert_ok!().assert_json!({ page: "login" })
		Ok({})
	})

	authenticate_token_gives_a_request_without_a_token_401 : Test
	authenticate_token_gives_a_request_without_a_token_401 = Test.new("AuthenticateToken gives a request without a token 401", |{}| {
		_ = Test.get!("/api/me").assert_status!(401)
		Ok({})
	})

	authenticate_token_gives_an_unknown_token_401 : Test
	authenticate_token_gives_an_unknown_token_401 = Test.new("AuthenticateToken gives an unknown token 401", |{}| {
		_ = Test.request("/api/me").with_token("unknown").send!().assert_status!(401)
		Ok({})
	})

	authenticate_token_gives_a_token_of_a_missing_user_401 : Test
	authenticate_token_gives_a_token_of_a_missing_user_401 = Test.new("AuthenticateToken gives the token of a missing user 401", |{}| {
		_ = ApiToken.create!({ user_id: 999, token: "orphan" })?
		_ = Test.request("/api/me").with_token("orphan").send!().assert_status!(401)
		Ok({})
	})

	authenticate_token_gives_the_handler_the_user_of_the_token : Test
	authenticate_token_gives_the_handler_the_user_of_the_token = Test.new("AuthenticateToken gives Auth.id! and Auth.user! the user of the token", |{}| {
		user = User.factory().create!()?
		_ = ApiToken.create!({ user_id: user.id, token: "secret" })?
		_ = Test.request("/api/me").header("Authorization", "bearer secret").send!().assert_ok!().assert_json!({ id: user.id, name: user.name })
		Ok({})
	})
}
