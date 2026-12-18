import pf.Inertia
import pf.Laravel
import pf.Request

Welcome := [].{
	show! : Request => Try(Inertia.Page, Laravel.Error)
	show! = |_request| Ok(Inertia.render("Welcome", { laravelVersion: Laravel.version!() }))
}
