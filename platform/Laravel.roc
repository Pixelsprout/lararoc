import HostLaravel
import Response

Laravel := [].{

	## A framework error. An app can pass it up and cannot read it.
	Failure :: [Host(U64), Message(Str)].{

		## The host keeps the original error behind the handle.
		from_host : U64 -> Failure
		from_host = |handle| Host(handle)

		## A failure that the platform finds in Roc. The host renders it as `Error::msg`.
		from_message : Str -> Failure
		from_message = |text| Message(text)

		## For `Reply`: handle 0 means no host error.
		to_host : Failure -> { handle : U64, message : Str }
		to_host = |failure| match failure {
			Host(handle) => { handle, message: "" }
			Message(text) => { handle: 0, message: text }
		}
	}

	Error : [Abort(U16), MissingEnv(Str), Framework(Failure)]

	## The success type stays `Response`: a generic one leaves `out` unresolved in
	## `Route.fallback(|_request| Laravel.abort(404))`. A `Page` or `Redirect` handler returns
	## `Err(Abort(status))`.
	abort : U16 -> Try(Response, [Abort(U16)])
	abort = |status| Err(Abort(status))

	version! : () => Str
	version! = || HostLaravel.version!({})
}

expect Laravel.Failure.to_host(Laravel.Failure.from_host(7)) == { handle: 7, message: "" }
expect Laravel.Failure.to_host(Laravel.Failure.from_message("no row")) == { handle: 0, message: "no row" }
