import Laravel
import Problems
import Reply
import Request

## A private broadcast channel and its authorize function, which accepts or refuses one subscription.
Channel := { name : Str, authorize : Request => Try(Bool, Laravel.Error) }.{
	private : Str, (Request => Try(Bool, Laravel.Error)) -> Channel
	private = |name, authorize| { name, authorize }

	run_for_host! : List(Channel), U64, Request => Reply
	run_for_host! = |channels, index, request| match channels.get(index) {
		Ok(channel) => match (channel.authorize)(request) {
			Ok(accepted) => Reply.decision(accepted)
			Err(error) => Reply.from_error(error)
		}
		Err(_) => Reply.no_item("channel")
	}

	## The channel rules of the Application check.
	problems : List(Channel) -> List(Str)
	problems = |channels| Problems.names(Problems.labelled(channels.map(|channel| channel.name), "channel"))
}

allow! : Request => Try(Bool, Laravel.Error)
allow! = |_request| Ok(Bool.True)

expect Channel.problems([Channel.private("a", allow!), Channel.private("b", allow!)]) == []
expect Channel.problems([Channel.private("a", allow!), Channel.private("", allow!)]) == ["channel 2 has an empty name"]
expect Channel.problems([Channel.private("a", allow!), Channel.private("b", allow!), Channel.private("a", allow!)]) == ["channel 1 and channel 3 both have the name \"a\""]
