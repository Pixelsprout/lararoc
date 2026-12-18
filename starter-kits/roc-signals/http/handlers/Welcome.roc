import pf.RocSignals
import pf.Laravel
import pf.Request

Welcome := [].{
	show! : Request => Try(RocSignals.Page, Laravel.Error)
	show! = |_request| Ok(RocSignals.render("welcome-v1"))
}
