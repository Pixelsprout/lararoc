import pf.Test
import Authentication
import Registration

Tests := [].{
	all : List(Test)
	all = [
		Registration.the_register_page_renders,
		Registration.a_guest_registers_and_is_logged_in,
		Registration.register_needs_an_unused_email,
		Registration.register_needs_a_confirmed_password,
		Registration.register_keeps_the_input_except_the_password,
		Authentication.the_login_page_renders,
		Authentication.a_user_logs_in,
		Authentication.a_wrong_password_does_not_log_in,
		Authentication.login_returns_a_guest_to_the_page_they_asked_for,
		Authentication.a_guest_is_sent_to_login,
		Authentication.a_user_is_sent_away_from_login,
		Authentication.a_user_logs_out,
		Authentication.every_page_shares_the_logged_in_user,
	]
}
