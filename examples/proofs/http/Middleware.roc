import pf.Inertia
import pf.Laravel
import pf.Middleware as PfMiddleware
import pf.Nullable
import pf.Request
import pf.Session

Middleware := [].{
	inertia : PfMiddleware
	inertia = Inertia.middleware({ share!, error_page: "Error" })

	share! : Request => Try({ status : Nullable(Str), shared : Str }, Laravel.Error)
	share! = |_request| {
		status : Try(Str, [NotFound])
		status = Session.get!("status")
		Ok({ status: Nullable.from_try(status), shared: "yes" })
	}

	pass : PfMiddleware
	pass = PfMiddleware.new(|request, next| Ok(next.run!(request)))

	## Changes the response of `next.run!` for `/stamped`, and reads its headers for `/peek`.
	stamp : PfMiddleware
	stamp = PfMiddleware.new(|request, next| {
		response = next.run!(request)
		if request.path() == "/stamped" {
			Ok(response.status(203).header("X-Stamp", "yes"))
		} else if request.path() == "/peek" {
			seen = match response.find_header("X-From-Handler") {
				Ok(value) => value
				Err(NotFound) => "nothing"
			}
			Ok(response.header("X-Seen", seen).header("x-replaced", "by the middleware"))
		} else {
			Ok(response)
		}
	})
}
