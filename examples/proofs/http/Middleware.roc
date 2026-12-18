import pf.Auth
import pf.Inertia
import pf.Laravel
import pf.Middleware as PfMiddleware
import pf.Nullable
import pf.Request
import pf.Session
import ../models/User as User

Middleware := [].{
	inertia : PfMiddleware
	inertia = Inertia.middleware({ share!, error_page: "Error" })

	share! : Request => Try({ status : Nullable(Str), shared : Str, auth : { user : Nullable({ id : I64, name : Str }) } }, Laravel.Error)
	share! = |_request| {
		status : Try(Str, [NotFound])
		status = Session.get!("status")
		user : Try(User, [Guest])
		user = Auth.user!()?
		Ok({
			status: Nullable.from_try(status),
			shared: "yes",
			auth: { user: Nullable.from_try(user.map_ok(|u| { id: u.id, name: u.name })) },
		})
	}

	pass : PfMiddleware
	pass = PfMiddleware.new(|request, next| Ok(next.run!(request)))

	## Changes the response of `next.run!` for `/stamped`, and reads its headers for `/peek`.
	## Names the logged-in user for `/middleware/user`.
	stamp : PfMiddleware
	stamp = PfMiddleware.new(|request, next| {
		if request.path() == "/bytes" {
			body = request.bytes!()?
			return Ok(next.run!(request).header("X-Length", body.len().to_str()))
		}
		if request.path() == "/middleware/user" {
			user : Try(User, [Guest])
			user = Auth.user!()?
			name = match user {
				Ok(found) => found.name
				Err(Guest) => "guest"
			}
			id = match Auth.id!() {
				Ok(found) => found.to_str()
				Err(_) => "none"
			}
			Ok(next.run!(request).header("X-User", name).header("X-User-Id", id))
		} else {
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
		}
	})
}
