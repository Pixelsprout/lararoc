import pf.Laravel
import pf.Log
import ../events/ExampleEvent as ExampleEvent

Example := [].{
	handle! : ExampleEvent => Try({}, Laravel.Error)
	handle! = |event| {
		Log.info!("Example event received", { id: event.id })
		Ok({})
	}
}
