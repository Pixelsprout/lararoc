import Application
import Middleware
import Migration
import Route
import Schedule

## The description of the Application that the host reads one time at start, as JSON text.
## The host reads it into `AppDescription` in `host/src/bridge/describe.rs`.
Describe := [].{
	describe : Application -> Str
	describe = |application| Json.to_str({
		web: application.routing.web.map(route),
		api: application.routing.api.map(route),
		guard: match application.auth {
			NoGuard => { enabled: Bool.False, table: "", columns: [] }
			Session({ table, columns, .. }) => { enabled: Bool.True, table, columns }
		},
		listeners: application.events.map(|listener| listener.name),
		migrations: application.migrations.map(Migration.describe),
		channels: application.routing.channels.map(|channel| channel.name),
		health: application.routing.health,
		commands: application.commands.map(|command| { name: command.name, description: command.description }),
		schedule: application.schedule.map(Schedule.describe),
		tests: application.tests.map(|test| { name: test.name(), env: test.env() }),
		middleware: {
			global: Middleware.describe(application.middleware.global),
			web: Middleware.describe(application.middleware.web),
			api: Middleware.describe(application.middleware.api),
		},
	})
}

route : Route -> { method : Str, uri : Str, name : Str, without : List(Str), middleware : List(Str) }
route = |r| {
	method: r.method,
	uri: r.uri,
	without: r.without.map(Middleware.built_in_name),
	middleware: r.with_middleware.map(Middleware.route_built_in_name),
	name: match r.name {
		Unnamed => ""
		Named(text) => text
	},
}
