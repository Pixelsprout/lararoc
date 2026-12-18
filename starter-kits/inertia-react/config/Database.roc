import pf.Config

Database := [].{
	database : Config.Env -> Config.Database
	database = |env|
		Config.Database.from_env(env)
			.add_connection("postgres", Config.Connection.new("postgres://postgres@127.0.0.1/laravel"))
			.apply_env(env)
}
