import pf.Model
import pf.Nullable
import pf.Timestamp

Note := {
	id : I64,
	title : Str,
	body : Nullable(Str),
	created_at : Timestamp,
	updated_at : Timestamp,
}.{
	parser_for : _
	table = || "notes"

	create! : Model.Create(Note, { title : Str, body : Nullable(Str) })
	create! = Model.create!

	query : Model.Query(Note)
	query = Model.query

	update! : Model.Update(Note, { title : Str, body : Nullable(Str) })
	update! = Model.update!

	delete! : Model.Delete(Note)
	delete! = Model.delete!

	id = |note| note.id
}
