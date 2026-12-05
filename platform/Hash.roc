import HostHash
import Laravel
import PasswordHash

Hash := [].{
	make! : Str => Try(PasswordHash, Laravel.Error)
	make! = |plain| match HostHash.make!(plain) {
		Ok(hash) => Ok(PasswordHash.{ hash })
		Err(message) => Err(Framework(Laravel.Failure.{ message }))
	}
}
