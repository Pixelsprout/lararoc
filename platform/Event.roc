import HostEvent
import Laravel
import Problems
import Reply

## One registered listener. The payload crosses the host as JSON text.
Event := { name : Str, handle : Str => Try({}, Laravel.Error) }.{
	listen : (ev => Try({}, Laravel.Error)) -> Event
		where [
			ev.Json.Parseable([InvalidJson(Str)]),
			ev.name : () -> Str,
		]
	listen = |handle!| {
		E : ev
		{
			name: E.name(),
			handle: |payload| {
				parsed : Try(ev, [InvalidJson(Str)])
				parsed = Json.parse(payload)
				match parsed {
					Ok(value) => handle!(value)
					Err(InvalidJson(message)) => Err(Framework(Laravel.Failure.from_message("the listener of ${E.name()} cannot read the payload ${payload}: ${message}")))
				}
			},
		}
	}

	dispatch! : ev => Try({}, Laravel.Error)
		where [
			ev.Json.Encodable([]),
			ev.name : () -> Str,
		]
	dispatch! = |value| {
		E : ev
		reply = HostEvent.dispatch!(E.name(), Json.to_str(value))
		match reply.kind {
			0 => Ok({})
			4 => Err(Abort(reply.status))
			_ => Err(Framework(Laravel.Failure.from_host(reply.failure)))
		}
	}

	run_for_host! : List(Event), U64, Str => Reply
	run_for_host! = |events, index, payload| match events.get(index) {
		Ok(listener) => Reply.from_try((listener.handle)(payload))
		Err(_) => Reply.no_item("listener")
	}

	## The event rules of the Application check.
	problems : List(Event) -> List(Str)
	problems = |events| {
		var $found = []
		var $position = 0.U64
		for listener in events {
			$position = $position + 1
			if listener.name.is_empty() {
				$found = $found.append("listener ${$position.to_str()} listens to an event with an empty name")
			}
		}
		$found
	}
}
