import pf.Model
import pf.Timestamp

Note := {
	id : I64,
	title : Str,
	author : Str,
	created_at : Timestamp,
	updated_at : Timestamp,
}.{
	parser_for : _
	table = || "notes"

	Fillable : { title : Str, author : Str }

	create! : Model.Create(Note, Fillable)
	create! = Model.create!

	find! : Model.Find(Note)
	find! = Model.find!

	find_or_fail! : Model.FindOrFail(Note)
	find_or_fail! = Model.find_or_fail!

	first_where! : Model.FirstWhere(Note, _)
	first_where! = Model.first_where!

	query : Model.Query(Note)
	query = Model.query

	update! : Model.Update(Note, { title : Str })
	update! = Model.update!

	delete! : Model.Delete(Note)
	delete! = Model.delete!

	id = |note| note.id

	title : Note -> Str
	title = |note| note.title

	author : Note -> Str
	author = |note| note.author

	to_prop : Note -> { id : I64, title : Str }
	to_prop = |note| { id: note.id, title: note.title }
}
