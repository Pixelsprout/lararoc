import pf.Model
import pf.Nullable
import pf.Timestamp

Author := {
	id : I64,
	username : Str,
	created_at : Nullable(Timestamp),
	updated_at : Nullable(Timestamp),
}.{
	parser_for : _
	table = || "authors"

	Fillable : { id : I64, username : Str, created_at : Timestamp, updated_at : Timestamp }

	create! : Model.Create(Author, Fillable)
	create! = Model.create!

	find_or_fail! : Model.FindOrFail(Author)
	find_or_fail! = Model.find_or_fail!

	query : Model.Query(Author)
	query = Model.query

	to_prop = |author| {
		id: author.id,
		username: author.username,
		created_at: time(author.created_at),
		updated_at: time(author.updated_at),
	}

	time : Nullable(Timestamp) -> Nullable(Str)
	time = |value| match value {
		Value(timestamp) => Value(timestamp.to_rfc3339())
		Null => Null
	}
}
