import pf.Hash
import pf.Laravel
import ../events/Ordered as Ordered
import ../events/Refused as Refused
import ../models/User as User

## Each listener writes one user, so a test can see which listeners ran and in which order.
Writers := [].{
	first! : Ordered => Try({}, Laravel.Error)
	first! = |event| write!("first", event.label)

	second! : Ordered => Try({}, Laravel.Error)
	second! = |event| write!("second", event.label)

	refuse! : Refused => Try({}, Laravel.Error)
	refuse! = |_event| Err(Abort(422))

	after_refusal! : Refused => Try({}, Laravel.Error)
	after_refusal! = |event| write!("after", event.reason)

	write! : Str, Str => Try({}, Laravel.Error)
	write! = |listener, label| {
		_user = User.create!({
			name: listener,
			email: "${listener}-${label}@example.com",
			email_verified_at: Null,
			password: Hash.make!("password")?,
		})?
		Ok({})
	}
}
