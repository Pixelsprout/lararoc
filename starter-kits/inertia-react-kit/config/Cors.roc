import pf.Config

Cors := [].{
	cors : Config.Env -> Config.Cors
	cors = |_env| Config.Cors.{
		paths: ["api/*"],
		methods: Any,
		origins: Any,
		origin_patterns: [],
		headers: Any,
		exposed_headers: [],
		max_age: Seconds(0),
		credentials: Bool.False,
	}
}

expect {
	cors = Cors.cors(Config.Env.from_pairs([]))
	cors.paths == ["api/*"] and cors.max_age == Seconds(0) and cors.origins == Any and !cors.credentials
}
