import pf.Config

## App-owned sections that only the feature tests read.
Proofs := [].{
	greeting : Config.Env -> { text : Str }
	greeting = |env| { text: env.get_or("PROOF_GREETING", "unset") }

	required : Config.Env -> Try({ key : Str }, [MissingEnv(Str)])
	required = |env| Ok({ key: env.require("PROOF_REQUIRED")? })
}

expect Proofs.greeting(Config.Env.from_pairs([("PROOF_GREETING", "hello")])) == { text: "hello" }
expect Proofs.greeting(Config.Env.from_pairs([])) == { text: "unset" }
expect Proofs.required(Config.Env.from_pairs([])) == Err(MissingEnv("PROOF_REQUIRED"))
