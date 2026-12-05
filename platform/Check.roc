import Application
import Migration
import Problems
import Route
import Test

## The Application check. Each subsystem module owns its rules in a `problems` function.
Check := [].{
	problems : Application -> List(Str)
	problems = |application| [
		Migration.problems(application.migrations),
		Route.problems(application.routing.web, application.routing.api),
		Test.problems(application.tests),
	].join()

	message : Application -> Try({}, Str)
	message = |application| {
		found = problems(application)
		if found.is_empty() {
			Ok({})
		} else {
			Err(Problems.message(found))
		}
	}
}
