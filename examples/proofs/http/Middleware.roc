import pf.Inertia
import pf.Laravel
import pf.Middleware as PfMiddleware
import pf.Nullable
import pf.Request
import pf.Session

Middleware := [].{
	inertia : PfMiddleware
	inertia = Inertia.middleware({ share!, error_page: "" })

	share! : Request => Try({ status : Nullable(Str), shared : Str }, Laravel.Error)
	share! = |_request| {
		status : Try(Str, [NotFound])
		status = Session.get!("status")
		Ok({ status: Nullable.from_try(status), shared: "yes" })
	}

	pass : PfMiddleware
	pass = PfMiddleware.new(|request, next| Ok(next.run!(request)))

	## Changes the status and adds a header on the response of `next.run!` for `/stamped`.
	stamp : PfMiddleware
	stamp = PfMiddleware.new(|request, next| {
		response = next.run!(request)
		if request.path() == "/stamped" {
			Ok(response.status(203).header("X-Stamp", "yes"))
		} else {
			Ok(response)
		}
	})
}
