import pf.Inertia
import pf.Laravel
import pf.Request
import pf.Response

Welcome := [].{
	show! : Request => Try(Response, Laravel.Error)
	show! = |_request| Ok(Inertia.render("Welcome", { laravelVersion: Laravel.version!() }))
}
