import Laravel
import Problems
import Reply
import Request

## A private broadcast channel and its authorize function, which accepts or refuses one subscription.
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

	## The channel rules of the Application check.
	problems : List(Channel) -> List(Str)
	problems = |channels| {
		var $named = []
		var $found = []
		var $position = 0.U64
		for channel in channels {
			$position = $position + 1
			label = "channel ${$position.to_str()}"
			if channel.name.is_empty() {
				$found = $found.append("${label} has an empty name")
			} else {
				$named = $named.append({ label, name: channel.name })
			}
		}
		$found.concat(Problems.repeated($named))
	}
}

allow! : Request => Try(Bool, Laravel.Error)
allow! = |_request| Ok(Bool.True)

expect Channel.problems([Channel.private("a", allow!), Channel.private("b", allow!)]) == []
expect Channel.problems([Channel.private("a", allow!), Channel.private("", allow!)]) == ["channel 2 has an empty name"]
expect Channel.problems([Channel.private("a", allow!), Channel.private("b", allow!), Channel.private("a", allow!)]) == ["channel 1 and channel 3 both have the name \"a\""]
