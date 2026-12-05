import HostLaravel
import Response

Laravel := [].{

	## The message of the original error. ADR 0005 makes it a host handle.
	Failure := { message : Str }

	Error : [Abort(U16), MissingEnv(Str), Framework(Failure)]

	abort : U16 -> Try(Response, [Abort(U16)])
	abort = |status| Err(Abort(status))

	version! : () => Str
	version! = || HostLaravel.version!({})
}
