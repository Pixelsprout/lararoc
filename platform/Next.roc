import HostMiddleware
import Request
import Response

## The rest of the pipeline after an app middleware.
Next := {}.{
	## The host continues with the original request, because `Request` has no setter.
	run! : Next, Request => Response
	run! = |_next, _request| {
		status = HostMiddleware.next!({})
		Response.downstream(status, HostMiddleware.headers!({}))
	}
}
