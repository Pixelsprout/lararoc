import pf.Config
import pf.Inertia
import pf.Laravel
import pf.Middleware
import pf.Nullable
import pf.Request
import pf.Session

HandleInertiaRequests := [].{
	middleware : Middleware
	middleware = Inertia.middleware({ share!, error_page: "Error" })

	share! : Request => Try({ name : Str, status : Nullable(Str) }, Laravel.Error)
	share! = |_request| {
		status : Try(Str, [NotFound])
		status = Session.get!("status")
		Ok({ name: Config.app!().name, status: Nullable.from_try(status) })
	}
}
