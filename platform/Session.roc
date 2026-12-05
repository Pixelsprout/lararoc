import HostSession
import Laravel

## The session of a request in the `web` group. A key uses dot notation.
Session := [].{
	## The caller's annotation selects the decoded type.
	get! : Str => Try(a, [NotFound]) where [a.Json.Parseable([InvalidJson(Str)])]
	get! = |key| {
		text = HostSession.get!(key)
		if text.is_empty() {
			Err(NotFound)
		} else {
			parsed : Try(a, [InvalidJson(Str)])
			parsed = Json.parse(text)
			match parsed {
				Ok(value) => Ok(value)
				Err(_) => Err(NotFound)
			}
		}
	}

	## True for a value that is not null.
	has! : Str => Bool
	has! = |key| HostSession.has!(key)

	put! : Str, a => Try({}, Laravel.Error) where [a.Json.Encodable([])]
	put! = |key, value| write!(0, key, Json.to_str(value))

	## The value lasts until the end of the next request.
	flash! : Str, a => Try({}, Laravel.Error) where [a.Json.Encodable([])]
	flash! = |key, value| write!(1, key, Json.to_str(value))

	forget! : Str => Try({}, Laravel.Error)
	forget! = |key| write!(2, key, "")
}

write! : U8, Str, Str => Try({}, Laravel.Error)
write! = |kind, key, value| {
	failure = HostSession.write!(kind, key, value)
	if failure.is_empty() {
		Ok({})
	} else {
		Err(Framework(Laravel.Failure.{ message: failure }))
	}
}
