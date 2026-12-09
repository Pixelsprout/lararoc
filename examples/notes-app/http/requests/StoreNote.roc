import pf.Laravel
import pf.Nullable
import pf.Request

## The note form of `Notes.store!`. The route group already requires a logged-in user.
StoreNote := { title : Str, body : Nullable(Str) }.{
	parser_for : _

	rules = || { title: [Required, String, Max(255)], body: [Nullable, String] }

	authorize! : Request => Try({}, Laravel.Error)
	authorize! = |_request| Ok({})
}
