import pf.Config
import pf.Nullable

Services := [].{
	sentry : Config.Env -> { dsn : Nullable(Str) }
	sentry = |env| { dsn: Nullable.from_try(env.get("SENTRY_DSN")) }
}

dsn_of : List((Str, Str)) -> Str
dsn_of = |pairs| match Services.sentry(Config.Env.from_pairs(pairs)).dsn {
	Value(text) => text
	Null => "null"
}

expect dsn_of([("SENTRY_DSN", "https://key@sentry.example/1")]) == "https://key@sentry.example/1"
expect dsn_of([("SENTRY_DSN", "")]) == "null"
expect dsn_of([]) == "null"
