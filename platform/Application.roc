import Auth
import Channel
import Command
import Config
import Event
import Laravel
import Middleware
import Migration
import Route
import Schedule
import Test

Application := {
	routing : Routing ?? Routing.{},
	seeder : ({} => Try({}, Laravel.Error)) ?? |{}| Ok({}),
	auth : Auth.Guard ?? Auth.none,
	middleware : Groups ?? Groups.{},
	commands : List(Command) ?? [],
	config : Sections ?? Sections.{},
	events : List(Event) ?? [],
	migrations : List(Migration) ?? [],
	schedule : List(Schedule) ?? [],
	tests : List(Test) ?? [],
}.{
	Routing := {
		web : List(Route) ?? [],
		api : List(Route) ?? [],
		channels : List(Channel) ?? [],
		## The path of the framework health check. Empty means no health check.
		health : Str ?? "",
	}

	## The app middleware of each group, after the framework middleware of the group.
	Groups := {
		global : List(Middleware.Operation) ?? [],
		web : List(Middleware.Operation) ?? [],
		api : List(Middleware.Operation) ?? [],
	}

	## The framework sections. The defaults give the framework defaults.
	Sections := {
		cors : (Config.Env -> Config.Cors) ?? |_env| Config.Cors.{},
		database : (Config.Env -> Config.Database) ?? |env| Config.Database.from_env(env),
	}
}
