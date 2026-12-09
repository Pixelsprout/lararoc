import pf.Laravel
import pf.Request
import ../../models/Note as Note

StoreNote := { title : Str, author : Str }.{
	parser_for : _

	rules = || { title: [Required, String, Max(255), Unique(Note.table(), "title")], author: [Required, String, Email] }

	authorize! : Request => Try({}, Laravel.Error)
	authorize! = |_request| Ok({})
}
