import pf.Factory
import pf.Fake
import pf.Laravel
import pf.Model
import pf.Nullable
import pf.Timestamp
import User

Note := {
	id : I64,
	user_id : I64,
	title : Str,
	body : Nullable(Str),
	created_at : Timestamp,
	updated_at : Timestamp,
}.{
	parser_for : _
	table = || "notes"

	Fillable : { user_id : I64, title : Str, body : Nullable(Str) }

	create! : Model.Create(Note, Fillable)
	create! = Model.create!

	find_or_fail! : Model.FindOrFail(Note)
	find_or_fail! = Model.find_or_fail!

	query : Model.Query(Note)
	query = Model.query

	update! : Model.Update(Note, { title : Str, body : Nullable(Str) })
	update! = Model.update!

	delete! : Model.Delete(Note)
	delete! = Model.delete!

	id = |note| note.id

	## The note as a prop. The JSON encoder has no `Timestamp`, so `updated_at` is RFC 3339 text.
	to_prop : Note -> { id : I64, title : Str, body : Nullable(Str), updated_at : Str }
	to_prop = |note| { id: note.id, title: note.title, body: note.body, updated_at: note.updated_at.to_rfc3339() }

	## Each note gets a new owner.
	factory : () -> Factory(Note, Fillable)
	factory = || Factory.new(|| definition!(User.factory().create!()?), Note.create!)

	## Each note belongs to the user, as Laravel `Note::factory()->for($user)`.
	factory_for : User -> Factory(Note, Fillable)
	factory_for = |owner| Factory.new(|| definition!(owner), Note.create!)

	definition! : User => Try(Fillable, Laravel.Error)
	definition! = |owner| Ok({
		user_id: owner.id,
		title: Fake.sentence!(),
		body: Value(Fake.paragraph!()),
	})
}
