import pf.Auth
import pf.Laravel
import pf.Request

StoreDraft := { title : Str }.{
	parser_for : _

	rules = || { title: [Required, String] }

	authorize! : Request => Try({}, Laravel.Error)
	authorize! = |_request| Auth.id!().map_ok(|_| {})
}
