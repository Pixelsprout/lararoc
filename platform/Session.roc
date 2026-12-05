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
	put! = |key, value| write!(key, Put(Json.to_str(value)))

	## The value lasts until the end of the next request.
	flash! : Str, a => Try({}, Laravel.Error) where [a.Json.Encodable([])]
	flash! = |key, value| write!(key, Flash(Json.to_str(value)))

	forget! : Str => Try({}, Laravel.Error)
	forget! = |key| write!(key, Forget)
}

write! : Str, HostSession.Write => Try({}, Laravel.Error)
write! = |key, change| {
	handle = HostSession.write!(key, change)
	if handle == 0 {
		Ok({})
	} else {
		Err(Framework(Laravel.Failure.from_host(handle)))
	}
}
