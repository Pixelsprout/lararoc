import Laravel
import Reply
import Request

## A private broadcast channel and its authorize function.
Channel := { name : Str, authorize : Request => Try(Bool, Laravel.Error) }.{
	private : Str, (Request => Try(Bool, Laravel.Error)) -> Channel
	private = |name, authorize| { name, authorize }

	## status 200 allows the subscription, 403 denies it.
	run_for_host! : List(Channel), U64, Request => Reply
	run_for_host! = |channels, index, request| match channels.get(index) {
		Ok(channel) => match (channel.authorize)(request) {
			Ok(allowed) => {
				kind: 0,
				status: if allowed {
					200
				} else {
					403
				},
				a: "",
				b: "",
				failure: 0,
			}
			Err(error) => Reply.from_error(error)
		}
		Err(_) => Reply.no_item("channel")
	}
}
