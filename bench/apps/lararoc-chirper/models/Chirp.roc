import pf.Model
import pf.Nullable
import pf.Timestamp

Chirp := {
	id : I64,
	text : Str,
	author_id : I64,
	created_at : Nullable(Timestamp),
	updated_at : Nullable(Timestamp),
}.{
	parser_for : _
	table = || "chirps"

	Fillable : { id : I64, text : Str, author_id : I64, created_at : Timestamp, updated_at : Timestamp }

	create! : Model.Create(Chirp, Fillable)
	create! = Model.create!

	query : Model.Query(Chirp)
	query = Model.query
}
