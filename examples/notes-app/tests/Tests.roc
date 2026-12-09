import pf.Test
import Authentication
import NoteCrud
import NoteValidation
import Ownership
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
		NoteCrud.the_index_lists_my_notes_newest_first_15_per_page,
		NoteCrud.page_two_has_the_rest,
		NoteCrud.a_user_creates_a_note,
		NoteCrud.the_flash_reaches_the_next_page,
		NoteCrud.an_empty_body_is_stored_as_null,
		NoteCrud.a_user_updates_a_note,
		NoteCrud.a_user_deletes_a_note,
		NoteValidation.a_note_needs_a_title,
		NoteValidation.a_title_has_at_most_255_characters,
		NoteValidation.the_errors_reach_the_page,
		NoteValidation.a_json_request_gets_422,
		NoteValidation.a_shouted_title_redirects_back_with_errors_and_old_input,
		NoteValidation.the_app_rule_message_reaches_the_page,
		NoteValidation.a_shouted_title_gets_422,
		NoteValidation.the_update_form_has_the_same_app_rule,
		NoteValidation.a_long_shouted_title_gets_both_messages_in_order,
		Ownership.a_user_cannot_view_another_users_note,
		Ownership.a_user_cannot_edit_another_users_note,
		Ownership.a_user_cannot_update_another_users_note,
		Ownership.a_user_cannot_delete_another_users_note,
		Ownership.a_missing_note_is_404,
		Ownership.another_users_notes_are_not_listed,
	]
}
