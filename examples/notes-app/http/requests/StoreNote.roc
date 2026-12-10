import pf.Laravel
import pf.Nullable
import pf.Request
import pf.Rule

## The note form of `Notes.store!`. The route group already requires a logged-in user.
StoreNote := { title : Str, body : Nullable(Str) }.{
	parser_for : _

	rules = || { title: [Required, String, Max(255), Rule.custom(not_shouting)], body: [Nullable, String] }

	authorize! : Request => Try({}, Laravel.Error)
	authorize! = |_request| Ok({})
}

not_shouting : Str -> Try({}, Str)
not_shouting = |title|
	if title == title.with_ascii_uppercased() and title != title.with_ascii_lowercased() {
		Err("The :attribute must not be all capitals.")
	} else {
		Ok({})
	}

expect not_shouting("BUY MILK").is_err()
expect not_shouting("Buy milk").is_ok()
expect not_shouting("123").is_ok()
