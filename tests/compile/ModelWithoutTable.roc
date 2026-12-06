app [application] { pf: platform "../../platform/main.roc" }

import pf.Application
import pf.Laravel
import pf.Request
import pf.Response
import pf.Route

Draft := { id : I64, title : Str }.{
	parser_for : _
}

show! : Request => Try(Response, Laravel.Error)
show! = |request| {
	draft : Draft
	draft = request.model!("draft")?
	Ok(Response.json({ title: draft.title }))
}

application : Application
application = Application.{
	routing: Application.Routing.{ web: [Route.get("/drafts/{draft}", show!)], api: [] },
}
