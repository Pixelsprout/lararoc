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
}
