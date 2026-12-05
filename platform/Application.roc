import Auth
import Channel
import Event
import Laravel
import Migration
import Route
import Test

Application := {
	routing : Routing ?? Routing.{},
	seeder : ({} => Try({}, Laravel.Error)) ?? |{}| Ok({}),
	auth : Auth.Guard ?? Auth.none,
	events : List(Event) ?? [],
	migrations : List(Migration) ?? [],
	tests : List(Test) ?? [],
}.{
	Routing := {
		web : List(Route) ?? [],
		api : List(Route) ?? [],
		channels : List(Channel) ?? [],
	}
}
