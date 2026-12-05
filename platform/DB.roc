import HostDb
import Laravel

DB := [].{

	## The body takes no transaction argument. Each query of the body joins the transaction.
	transaction! : (() => Try(a, Laravel.Error)) => Try(a, Laravel.Error)
	transaction! = |body!| {
		HostDb.begin!({}).map_err(failure)?
		match body!() {
			Ok(value) => {
				HostDb.commit!({}).map_err(failure)?
				Ok(value)
			}
			Err(error) => {
				HostDb.rollback!({}).map_err(failure)?
				Err(error)
			}
		}
	}

	failure : U64 -> Laravel.Error
	failure = |handle| Framework(Laravel.Failure.from_host(handle))
}
