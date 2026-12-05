import HostConfig

## Config sections are pure functions of the Env. The section types live in this one module,
## because an app module named `Cors` cannot import a platform module named `Cors`.
Config := [].{
	App := { name : Str, env : Str, debug : Bool, url : Str }

	## The defaults are the framework defaults.
	Cors := {
		paths : List(Str) ?? ["api/*"],
		methods : Allowed ?? Any,
		origins : Allowed ?? Any,
		origin_patterns : List(Str) ?? [],
		headers : Allowed ?? Any,
		exposed_headers : List(Str) ?? [],
		max_age : [NoMaxAge, Seconds(U64)] ?? NoMaxAge,
		credentials : Bool ?? Bool.False,
	}

	Allowed : [Any, Only(List(Str))]

	## Steps that the host replays on the framework section, with the Env of the host.
	Database :: { steps : List(DatabaseStep) }.{
		from_env : Env -> Database
		from_env = |_env| { steps: [FromEnv] }

		add_connection : Database, Str, Connection -> Database
		add_connection = |database, name, connection| { steps: database.steps.append(AddConnection({ name, url: connection.url })) }

		apply_env : Database, Env -> Database
		apply_env = |database, _env| { steps: database.steps.append(ApplyEnv) }
	}

	DatabaseStep : [FromEnv, AddConnection({ name : Str, url : Str }), ApplyEnv]

	Connection :: { url : Str }.{
		new : Str -> Connection
		new = |url| { url: url }
	}

	## Runs the section with the Env of the host. The function is the key.
	get! : (Env -> a) => a
	get! = |section| section(Env.from_pairs(HostConfig.env!({}).map(|pair| (pair.key, pair.value))))

	app! : () => App
	app! = || {
		values = HostConfig.app!({})
		App.{ name: values.name, env: values.env, debug: values.debug, url: values.url }
	}

	## The framework sections as the JSON text that `host/src/bridge/config.rs` replays.
	sections_for_host! : (Env -> Cors), (Env -> Database) => Str
	sections_for_host! = |cors, database| get!(|env| Json.to_str({ cors: cors_json(cors(env)), database: database_json(database(env)) }))

	cors_json : Cors -> _
	cors_json = |cors| {
		paths: cors.paths,
		methods: allowed_json(cors.methods),
		origins: allowed_json(cors.origins),
		origin_patterns: cors.origin_patterns,
		headers: allowed_json(cors.headers),
		exposed_headers: cors.exposed_headers,
		max_age: match cors.max_age {
			NoMaxAge => { set: Bool.False, seconds: 0.U64 }
			Seconds(seconds) => { set: Bool.True, seconds }
		},
		credentials: cors.credentials,
	}

	allowed_json : Allowed -> { any : Bool, only : List(Str) }
	allowed_json = |allowed| match allowed {
		Any => { any: Bool.True, only: [] }
		Only(values) => { any: Bool.False, only: values }
	}

	database_json : Database -> List({ step : Str, name : Str, url : Str })
	database_json = |database| database.steps.map(|step| match step {
		FromEnv => { step: "from_env", name: "", url: "" }
		AddConnection({ name, url }) => { step: "add_connection", name, url }
		ApplyEnv => { step: "apply_env", name: "", url: "" }
	})
	Env := { pairs : List((Str, Str)) }.{
		from_pairs : List((Str, Str)) -> Env
		from_pairs = |pairs| Env.{ pairs }

		## The last pair with the key wins. A blank value, as Laravel reads it, is missing.
		get : Env, Str -> Try(Str, [Missing])
		get = |env, key| match env.pairs.find_last(|(name, _)| name == key) {
			Ok((_, value)) => if is_blank(value) { Err(Missing) } else { Ok(value) }
			Err(_) => Err(Missing)
		}

		get_or : Env, Str, Str -> Str
		get_or = |env, key, default| env.get(key) ?? default

		require : Env, Str -> Try(Str, [MissingEnv(Str)])
		require = |env, key| Ok(env.get(key) ? |Missing| MissingEnv(key))

		## An invalid value reads as missing, as `Env::get` of the framework reads it.
		bool : Env, Str -> Try(Bool, [Missing])
		bool = |env, key| {
			value = env.get(key)?.with_ascii_lowercased()
			if ["true", "(true)", "1", "on", "yes"].contains(value) {
				Ok(Bool.True)
			} else if ["false", "(false)", "0", "off", "no"].contains(value) {
				Ok(Bool.False)
			} else {
				Err(Missing)
			}
		}

		bool_or : Env, Str, Bool -> Bool
		bool_or = |env, key, default| env.bool(key) ?? default

		require_bool : Env, Str -> Try(Bool, [MissingEnv(Str)])
		require_bool = |env, key| Ok(env.bool(key) ? |Missing| MissingEnv(key))

		u64 : Env, Str -> Try(U64, [Missing])
		u64 = |env, key| Ok(U64.from_str(env.get(key)?) ? |_| Missing)

		u64_or : Env, Str, U64 -> U64
		u64_or = |env, key, default| env.u64(key) ?? default

		require_u64 : Env, Str -> Try(U64, [MissingEnv(Str)])
		require_u64 = |env, key| Ok(env.u64(key) ? |Missing| MissingEnv(key))
	}
}

is_blank : Str -> Bool
is_blank = |value| value.is_empty() or ["null", "empty", "(null)", "(empty)"].contains(value.with_ascii_lowercased())

env : Config.Env
env = Config.Env.from_pairs([("NAME", "Roc"), ("EMPTY", ""), ("NULLISH", "(null)"), ("YES", "on"), ("NO", "FALSE"), ("PORT", "8080"), ("BAD", "maybe")])

expect env.get("NAME") == Ok("Roc")
expect env.get("UNSET") == Err(Missing)
expect env.get("EMPTY") == Err(Missing)
expect env.get("NULLISH") == Err(Missing)
expect env.get_or("UNSET", "default") == "default"
expect env.require("NAME") == Ok("Roc")
expect env.require("UNSET") == Err(MissingEnv("UNSET"))
expect env.bool("YES") == Ok(Bool.True)
expect env.bool("NO") == Ok(Bool.False)
expect env.bool("BAD") == Err(Missing)
expect env.bool_or("UNSET", Bool.True) == Bool.True
expect env.require_bool("BAD") == Err(MissingEnv("BAD"))
expect env.u64("PORT") == Ok(8080)
expect env.u64("NAME") == Err(Missing)
expect env.u64_or("UNSET", 3) == 3
expect env.require_u64("PORT") == Ok(8080)
expect env.require_u64("UNSET") == Err(MissingEnv("UNSET"))
