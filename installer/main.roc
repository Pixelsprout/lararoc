app [main!] { pf: platform "https://github.com/roc-lang/basic-cli/releases/download/0.28.1/7brgwR8YUqfeGrkdfF1V4GPPN7DnP7ftqub9KcrTEZtr.tar.zst" }

import pf.Cmd
import pf.OsStr
import pf.Path
import pf.Stderr
import pf.Stdout
import Starter

main! : List(OsStr.OsStr) => Try({}, [Exit(I32)])
main! = |raw| {
	outcome = match parse(raw.map(OsStr.display)) {
		Ok(Help) => Stdout.line!(usage)
		Ok(New(dir)) => new!(dir)
		Err(problem) => Err(problem)
	}
	match outcome {
		Ok({}) => Ok({})
		Err(problem) => {
			{ text, code } = explain(problem)
			Stderr.line!(text) ?? {}
			Err(Exit(code))
		}
	}
}

parse : List(Str) -> Try([Help, New(Str)], [UnknownCommand(Str), BadArguments(List(Str))])
parse = |args|
	match args {
		[] | ["help"] | ["--help"] | ["-h"] => Ok(Help)
		["new", dir] if !dir.starts_with("-") => Ok(New(dir.drop_suffix("/")))
		["new", .. as extra] => Err(BadArguments(extra))
		[command, ..] => Err(UnknownCommand(command))
	}

new! : Str => Try({}, _)
new! = |dir| {
	if !Cmd.check_available!("roc") {
		return Err(NoRoc)
	}
	if Path.exists!(Path.utf8(dir))? {
		return Err(DirExists(dir))
	}
	for file in Starter.files {
		target = "${dir}/${file.path}"
		Path.create_all!(Path.utf8(Str.join_with(target.split_on("/").drop_last(1), "/")))?
		Path.write_bytes!(Path.utf8(target), file.bytes)?
	}
	Path.copy!(Path.utf8("${dir}/.env.example"), Path.utf8("${dir}/.env"))?
	Stdout.line!("Created ${dir} from laravel-roc ${Starter.version}.\n")?

	installed = Cmd.new("roc").arg("version").capture!()?.trim()
	if installed != "Roc compiler version ${Starter.roc_version}" {
		Stderr.line!("Warning: this release pins Roc ${Starter.roc_version}, and `roc version` gives \"${installed}\". The next steps can fail.\n")?
	}

	npm = Cmd.check_available!("npm")
	if !npm {
		Stderr.line!("Warning: npm is not installed, so `npm install` is skipped. Install Node, then run `npm install` in ${dir}.\n")?
	}
	steps = [["roc", "main.roc", "key:generate"], ["roc", "main.roc", "migrate", "--seed"]].concat(if (npm) [["npm", "install"]] else [])
	run_steps!(dir, steps)?

	Stdout.line!(next_steps(dir))?
	Ok({})
}

## Run each command in the new app, and stop at the first that fails.
run_steps! : Str, List(List(Str)) => Try({}, [SetupFailed({ dir : Str, failed : List(Str), rest : List(List(Str)) }), Interrupted, StdoutErr(_)])
run_steps! = |dir, steps|
	match steps {
		[] => Ok({})
		[step, .. as rest] => {
			Stdout.line!("Running `${Str.join_with(step, " ")}`")?
			command = match step {
				[program, .. as args] => Cmd.new(OsStr.from_str(program)).args(args.map(OsStr.from_str))
				[] => Cmd.new("true")
			}
			match command.cwd(Path.utf8(dir)).call!() {
				Ok({}) => run_steps!(dir, rest)
				Err(_) => Err(SetupFailed({ dir, failed: step, rest }))
			}
		}
	}

next_steps : Str -> Str
next_steps = |dir|
	\\
	\\Start the HTTP server:
	\\
	\\  cd ${dir}
	\\  roc main.roc serve
	\\
	\\In a second terminal, start the Vite development server:
	\\
	\\  npm run dev:vite
	\\
	\\Then open http://localhost:8000.

usage : Str
usage =
	\\Create a laravel-roc application.
	\\
	\\Usage:
	\\  roc run laravel_roc new <DIR>
	\\
	\\new writes the starter application into DIR, which must not exist. Then it
	\\creates .env, generates the application key, runs the migrations and the
	\\seeder, and installs the npm packages.

explain : _ -> { code : I32, text : Str }
explain = |problem|
	match problem {
		UnknownCommand(command) => { code: 2, text: "There is no command \"${command}\". The only command is new.\n\n${usage}" }
		BadArguments(_) => { code: 2, text: "new takes one argument, the directory of the new application.\n\n${usage}" }
		NoRoc => { code: 1, text: "roc is not on your PATH. new runs `roc main.roc` in the new application, so it needs roc." }
		DirExists(dir) => { code: 1, text: "${dir} already exists, so new changed nothing. Choose a new directory." }
		SetupFailed({ dir, failed, rest }) => {
			commands = [failed].concat(rest).map(|step| "  ${Str.join_with(step, " ")}")
			{ code: 1, text: "\n`${Str.join_with(failed, " ")}` failed. The application is in ${dir}. Read the error above, fix the problem, then run these commands in ${dir}:\n\n${Str.join_with(commands, "\n")}" }
		}
		other => { code: 1, text: Str.inspect(other) }
	}

expect parse([]) == Ok(Help)
expect parse(["new", "my-app/"]) == Ok(New("my-app"))
expect parse(["new"]) == Err(BadArguments([]))
expect parse(["new", "a", "b"]) == Err(BadArguments(["a", "b"]))
expect parse(["new", "--force"]) == Err(BadArguments(["--force"]))
expect parse(["make"]) == Err(UnknownCommand("make"))
