import pf.Auth
import pf.Factory
import pf.Fake
import pf.Hash
import pf.Laravel
import pf.Model
import pf.Nullable
import pf.PasswordHash
import pf.RememberToken
import pf.Timestamp

User := {
	id : I64,
	name : Str,
	email : Str,
	email_verified_at : Nullable(Timestamp),
	password : PasswordHash,
	remember_token : Nullable(RememberToken),
	created_at : Timestamp,
	updated_at : Timestamp,
}.{
	parser_for : _
	table = || "users"

	auth : Auth.Provider(User)
	auth = Auth.provider()

	Fillable : {
		name : Str,
		email : Str,
		email_verified_at : Nullable(Timestamp),
		password : PasswordHash,
	}

	create! : Model.Create(User, Fillable)
	create! = Model.create!

	## The user as a shared prop, without the hidden columns `password` and `remember_token`.
	to_prop : User -> { id : I64, name : Str, email : Str }
	to_prop = |user| { id: user.id, name: user.name, email: user.email }

	factory : () -> Factory(User, Fillable)
	factory = || Factory.new(definition!, User.create!)

	definition! : () => Try(Fillable, Laravel.Error)
	definition! = || Ok({
		name: Fake.name!(),
		email: Fake.unique_email!(),
		email_verified_at: Value(Timestamp.now!()),
		password: Hash.make!("password")?,
	})
}
