import pf.Auth
import pf.Inertia
import pf.Laravel
import pf.Middleware
import pf.Nullable
import pf.Request
import ../../models/User as User

HandleInertiaRequests := [].{
	middleware : Middleware
	middleware = Inertia.middleware({ share!, error_page: "Error" })

	## Inertia adds the `errors` prop to every page by itself.
	share! : Request => Try({ auth : { user : Nullable({ id : I64, name : Str, email : Str }) } }, Laravel.Error)
	share! = |_request| {
		user : Try(User, [Guest])
		user = Auth.user!()?
		Ok({ auth: { user: Nullable.from_try(user.map_ok(User.to_prop)) } })
	}
}
