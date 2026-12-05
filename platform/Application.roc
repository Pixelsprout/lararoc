import Auth
import Channel
import Config
import Event
import Laravel
import Migration
import Route
import Test

Application := {
	routing : Routing ?? Routing.{},
	seeder : ({} => Try({}, Laravel.Error)) ?? |{}| Ok({}),
	auth : Auth.Guard ?? Auth.none,
	config : Sections ?? Sections.{},
	events : List(Event) ?? [],
	migrations : List(Migration) ?? [],
	tests : List(Test) ?? [],
}.{
	Routing := {
		web : List(Route) ?? [],
		api : List(Route) ?? [],
		channels : List(Channel) ?? [],
	}

	## The framework sections. The defaults give the framework defaults.
	Sections := {
		cors : (Config.Env -> Config.Cors) ?? |_env| Config.Cors.{},
		database : (Config.Env -> Config.Database) ?? |env| Config.Database.from_env(env),
	}
}
