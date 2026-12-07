import pf.Test
import ../models/User as User

Registration := [].{
	the_register_page_renders : Test
	the_register_page_renders = Test.new("the register page renders", |{}| {
		_ = Test.get!("/register").assert_inertia!(|page| page.component("Auth/Register"))
		Ok({})
	})

	a_guest_registers_and_is_logged_in : Test
	a_guest_registers_and_is_logged_in = Test.new("a guest registers and is logged in", |{}| {
		_ = Test.post("/register")
			.form({ name: "Ada", email: "ada@example.com", password: "password", password_confirmation: "password" })
			.send!()
			.assert_redirect_to!("/notes")
			.assert_authenticated!()
		Test.assert_database_has!("users", { name: "Ada", email: "ada@example.com" })
		Ok({})
	})

	register_needs_an_unused_email : Test
	register_needs_an_unused_email = Test.new("register needs an unused email", |{}| {
		_ = User.factory().state(|fields| { ..fields, email: "ada@example.com" }).create!()?
		_ = Test.post("/register")
			.from("/register")
			.form({ name: "Ada", email: "ada@example.com", password: "password", password_confirmation: "password" })
			.send!()
			.assert_redirect_to!("/register")
			.assert_invalid!(["email"])
			.assert_guest!()
		Test.assert_database_count!("users", 1)
		Ok({})
	})

	register_needs_a_confirmed_password : Test
	register_needs_a_confirmed_password = Test.new("register needs a confirmed password", |{}| {
		_ = Test.post("/register")
			.from("/register")
			.form({ name: "Ada", email: "ada@example.com", password: "password", password_confirmation: "other" })
			.send!()
			.assert_invalid!(["password"])
		Test.assert_database_missing!("users", { email: "ada@example.com" })
		Ok({})
	})

	register_keeps_the_input_except_the_password : Test
	register_keeps_the_input_except_the_password = Test.new("register keeps the input except the password", |{}| {
		_ = Test.post("/register")
			.from("/register")
			.form({ name: "Ada", email: "ada@example.com", password: "password", password_confirmation: "other" })
			.send!()
			.assert_session_has_input!("name", "Ada")
			.assert_session_has_input!("email", "ada@example.com")
			.assert_session_missing_input!("password")
			.assert_session_missing_input!("password_confirmation")
		Ok({})
	})
}
