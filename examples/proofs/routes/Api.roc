import pf.Auth
import pf.Config
import pf.Log
import pf.Inertia
import pf.Nullable
import pf.Response
import pf.Route
import pf.Session
import ../config/Proofs as Proofs
import ../models/User as User

Api := [].{
	routes : List(Route)
	routes = [
		Route.get("/app", |_request| {
			section = Config.app!()
			Ok(Response.json({ name: section.name, env: section.env, debug: section.debug, url: section.url }))
		}),
		Route.get("/greeting", |_request| Ok(Response.json(Config.get!(Proofs.greeting)))),
		Route.get("/log", |_request| {
			Log.info!("Proof log line", { id: 7.U64, name: "proof" })
			Ok(Response.json({}))
		}),
		Route.get("/session/read", |_request| {
			status : Try(Str, [NotFound])
			status = Session.get!("status")
			Ok(Response.json({ status: Nullable.from_try(status), present: Session.has!("status") }))
		}),
		Route.get("/session/put", |_request| {
			Session.put!("status", "no session")?
			Ok(Response.json({}))
		}),
		Route.get("/page", |_request| Ok(Inertia.render("Page", {}))),
		Route.get("/flash", |_request| Ok(Response.json({}).flash("toast", "never shown"))),
		Route.get("/required", |_request| Ok(Response.json(Config.get!(Proofs.required)?))),
		Route.get("/me", |_request| {
			user : Try(User, [Guest])
			user = Auth.user!()?
			match user {
				Ok(found) => Ok(Response.json({ id: Auth.id!()?, name: found.name }))
				Err(Guest) => Err(Abort(401))
			}
		}).middleware(AuthenticateToken),
	]
}
