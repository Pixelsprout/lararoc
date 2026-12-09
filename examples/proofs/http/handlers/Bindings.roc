import pf.DB
import pf.Laravel
import pf.Request
import pf.Response
import ../../models/Note as Note

Bindings := [].{
	twice! : Request => Try(Response, Laravel.Error)
	twice! = |request| {
		first : Note
		first = request.model!("note")?
		second : Note
		second = request.model!("note")?
		Ok(Response.json({ first: first.title(), second: second.title() }))
	}

	write! : Request => Try(Response, Laravel.Error)
	write! = |request| {
		before : Note
		before = request.model!("note")?
		_ = before.update!({ title: "changed" })?
		after : Note
		after = request.model!("note")?
		Ok(Response.json({ before: before.title(), after: after.title() }))
	}

	## The binding in the transaction finds the written row, and the rollback takes the write back.
	rollback! : Request => Try(Response, Laravel.Error)
	rollback! = |request| {
		note : Note
		note = request.model!("note")?
		result = DB.transaction!(|| {
			_ = note.update!({ title: "changed" })?
			_inside : Note
			_inside = request.model!("note")?
			Err(Abort(409))
		})
		match result {
			Err(Abort(409)) => {
				after : Note
				after = request.model!("note")?
				Ok(Response.json({ after: after.title() }))
			}
			Err(error) => Err(error)
			Ok(_) => Err(Abort(500))
		}
	}
}
