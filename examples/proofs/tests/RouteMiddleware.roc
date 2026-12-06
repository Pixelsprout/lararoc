import pf.Test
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
}
