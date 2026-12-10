app [main!] { pf: platform "https://github.com/roc-lang/basic-cli/releases/download/0.28.1/7brgwR8YUqfeGrkdfF1V4GPPN7DnP7ftqub9KcrTEZtr.tar.zst" }

import pf.Cmd
import pf.Duration
import pf.Env
import pf.Monotonic
import pf.OsStr
import pf.Path
import pf.Signal
import pf.Sleep
import pf.Stderr
import pf.Stdout
import Starter

main! : List(OsStr.OsStr) => Try({}, [Exit(I32)])
main! = |raw| {
	outcome = match parse(raw.map(OsStr.display)) {
		Ok(Help) => Stdout.line!(usage)
		Ok(New(dir)) => new!(dir)
		Ok(Dev) => dev!()
		Ok(Forward(command)) => forward!(command)
		Err(problem) => Err(problem)
	}
	match outcome {
		Ok({}) => Ok({})
		Err(ExitCode(code)) => Err(Exit(code))
		Err(Interrupted) => Err(Exit(130))
		Err(problem) => {
			{ text, code } = explain(problem)
			Stderr.line!(text) ?? {}
			Err(Exit(code))
		}
	}
}

parse : List(Str) -> Try([Help, New(Str), Dev, Forward(List(Str))], [BadArguments(Str, List(Str))])
parse = |args|
	match args {
		[] | ["help"] | ["--help"] | ["-h"] => Ok(Help)
		["new", dir] if !dir.starts_with("-") => Ok(New(dir.drop_suffix("/")))
		["new", .. as extra] => Err(BadArguments("new", extra))
		["dev"] => Ok(Dev)
		["dev", .. as extra] => Err(BadArguments("dev", extra))
		["--", .. as command] => Ok(Forward(command))
		command => Ok(Forward(command))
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
	Stdout.line!("Created ${dir} from lararoc ${Starter.version}.\n")?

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

## The nearest directory, from the current one up, that holds a main.roc.
app_root! : () => Try(Path.Path, [NoApp(Path.Path), CwdUnavailable])
app_root! = || {
	cwd = Env.cwd!()?
	for dir in cwd.ancestors() {
		if dir.join("main.roc").is_file!() ?? False {
			return Ok(dir)
		}
	}
	Err(NoApp(cwd))
}

## Run `roc main.roc <command>` in the app root, and exit with its exit code.
forward! : List(Str) => Try({}, _)
forward! = |command| {
	root = app_root!()?
	output = Cmd.new("roc").args(["main.roc"].concat(command).map(OsStr.from_str)).cwd(root).inherit_stdio().run!()?
	match output.status {
		Exited(0) => Ok({})
		Exited(code) => Err(ExitCode(code))
		Signaled(signal) => Err(ExitCode(128 + signal))
	}
}

Process : [Running(Cmd.Child, List(U8)), Stopped]

## The modified time of each watched file, by its path from the app root.
Snapshot : List((Str, I128))

## `stale_env` is True while the server runs with an older .env, because the check failed when .env changed.
DevState : { root : Path.Path, server : Process, vite : Process, snapshot : Snapshot, stale_env : Bool, polled : Monotonic.Monotonic }

dev! : () => Try({}, _)
dev! = || {
	root = app_root!()?
	Signal.catch!([Interrupt])?

	vite = if Cmd.check_available!("npm") {
		Running(start!(root, "npm", ["run", "dev:vite"])?, [])
	} else {
		Stderr.line!("Warning: npm is not installed, so dev does not start Vite. Install Node, then run `npm install` in ${root.display()}.")?
		Stopped
	}
	server = if check!(root)? serve!(root)? else Stopped

	var $state = { root, server, vite, snapshot: snapshot!(root), stale_env: False, polled: Monotonic.now!() }
	var $outcome = Ok({})
	while True {
		match tick!($state) {
			Ok(next) => {
				$state = next
			}
			Err(Interrupted) => break
			Err(problem) => {
				$outcome = Err(problem)
				break
			}
		}
	}

	_ = Signal.poll!()
	stop!($state.server)?
	stop!($state.vite)?
	$outcome
}

tick! : DevState => Try(DevState, _)
tick! = |state| {
	server = drain!(Server, state.server)?
	vite = drain!(Vite, state.vite)?
	Sleep.millis!(50)?
	if state.polled.elapsed!().to_millis() < 300 {
		return Ok({ ..state, server, vite })
	}
	snapshot = snapshot!(state.root)
	next = { ..state, server, vite, snapshot, polled: Monotonic.now!() }
	running = match server {
		Running(_, _) => if state.stale_env Stale else Running
		Stopped => Stopped
	}
	match reaction(running, state.snapshot, snapshot) {
		Wait => Ok(next)
		Start =>
			if check!(state.root)? {
				Ok({ ..next, server: serve!(state.root)?, stale_env: False })
			} else {
				Ok(next)
			}
		Restart =>
			if check!(state.root)? {
				stop!(server)?
				Stdout.line!("Restarting the server, because .env changed.")?
				Ok({ ..next, server: serve!(state.root)?, stale_env: False })
			} else {
				Stderr.line!("The check failed, so the server keeps the old .env until the app compiles.")?
				Ok({ ..next, stale_env: True })
			}
	}
}

## A running server reloads its own Roc code, but it reads .env only when it starts.
reaction : [Running, Stale, Stopped], Snapshot, Snapshot -> [Wait, Start, Restart]
reaction = |server, before, after| {
	env = |files| files.find_first(|(path, _)| path == ".env")
	if before == after {
		Wait
	} else {
		match server {
			Stopped => Start
			Stale => Restart
			Running => if env(before) == env(after) Wait else Restart
		}
	}
}

serve! : Path.Path => Try(Process, _)
serve! = |root| Ok(Running(start!(root, "roc", ["main.roc", "serve"])?, []))

## Start a child in its own process group, so that dev can stop it and its descendants.
start! : Path.Path, Str, List(Str) => Try(Cmd.Child, _)
start! = |root, program, args|
	Cmd.new(OsStr.from_str(program))
		.args(args.map(OsStr.from_str))
		.cwd(root)
		.stdin(Null)
		.stdout(Pipe)
		.stderr(MergeWithStdout)
		.manage_tree(True)
		.spawn!()

stop! : Process => Try({}, _)
stop! = |process|
	match process {
		Running(child, _) => child.close!()
		Stopped => Ok({})
	}

## Print the output that the child has ready, with its label. A child that has exited becomes `Stopped`.
drain! : [Server, Vite], Process => Try(Process, _)
drain! = |name, process|
	match process {
		Stopped => Ok(Stopped)
		Running(child, pending) => {
			var $rest = pending
			while True {
				match child.read!(Duration.zero) {
					Ok(Stdout(chunk)) | Ok(Stderr(chunk)) => {
						out = labelled(name, $rest, chunk)
						for line in out.lines {
							Stdout.line!(line)?
						}
						$rest = out.rest
					}
					Err(CmdErr(IOErr(TimedOut))) => return Ok(Running(child, $rest))
					Err(EndOfInput) => break
					Err(problem) => return Err(problem)
				}
			}
			if !$rest.is_empty() {
				for line in labelled(name, $rest, ['\n']).lines {
					Stdout.line!(line)?
				}
			}
			status = child.wait!()?.status
			ended = match status {
				Exited(code) => "exit code ${code.to_str()}"
				Signaled(signal) => "signal ${signal.to_str()}"
			}
			match name {
				Server => Stderr.line!("The server stopped with ${ended}. dev starts it again when a file changes.")?
				Vite => Stderr.line!("Vite stopped with ${ended}.")?
			}
			Ok(Stopped)
		}
	}

## Run `roc check main.roc`, and print its errors and warnings. Warnings alone pass.
check! : Path.Path => Try(Bool, _)
check! = |root| {
	output = Cmd.new("roc").args(["check", "main.roc"]).cwd(root).stderr(MergeWithStdout).run!()?
	match output.status {
		Exited(0) => Ok(True)
		Exited(2) => {
			Stdout.write_bytes!(output.stdout_bytes)?
			Ok(True)
		}
		_ => {
			Stdout.write_bytes!(output.stdout_bytes)?
			Ok(False)
		}
	}
}

## A file that disappears while dev reads it is left out.
snapshot! : Path.Path => Snapshot
snapshot! = |root| scan!(root, "")

scan! : Path.Path, Str => Snapshot
scan! = |root, dir| {
	entries = (if dir.is_empty() root else root.join(dir)).list!() ?? []
	var $found = []
	for entry in entries {
		name = (entry.filename() ?? entry).display()
		path = if dir.is_empty() name else "${dir}/${name}"
		if watched(path) {
			match entry.time_modified!() {
				Ok(time) => {
					$found = $found.append((path, time.to_nanos_since_epoch()))
				}
				Err(_) => {}
			}
		} else if !skipped_dir(name) and (entry.is_dir!() ?? False) {
			$found = $found.concat(scan!(root, path))
		}
	}
	$found
}

## The path is relative to the app root.
watched : Str -> Bool
watched = |path| {
	dirs = path.split_on("/").drop_last(1)
	!dirs.any(skipped_dir) and (path == ".env" or path.ends_with(".roc"))
}

## These directories hold no app source, and `node_modules` is large.
skipped_dir : Str -> Bool
skipped_dir = |name| name.starts_with(".") or ["node_modules", "storage", "public"].contains(name)

## The whole lines of a child's output, each after its label. A line without its newline waits in `rest` for the next chunk.
labelled : [Server, Vite], List(U8), List(U8) -> { lines : List(Str), rest : List(U8) }
labelled = |process, rest, chunk| {
	label = match process {
		Server => "server"
		Vite => "vite  "
	}
	parts = rest.concat(chunk).split_on('\n')
	lines = parts.drop_last(1).map(|line| "${label} | ${Str.from_utf8_lossy(line).drop_suffix("\r")}")
	{ lines, rest: parts.last() ?? [] }
}

next_steps : Str -> Str
next_steps = |dir|
	\\
	\\Start the server and Vite:
	\\
	\\  cd ${dir}
	\\  roc run lararoc dev
	\\
	\\Then open http://localhost:8000.

usage : Str
usage =
	\\Create and run lararoc applications.
	\\
	\\Usage:
	\\  roc run lararoc new <DIR>
	\\  roc run lararoc dev
	\\  roc run lararoc [--] <COMMAND> [ARGS...]
	\\
	\\new writes the starter application into DIR, which must not exist. Then it
	\\creates .env, generates the application key, runs the migrations and the
	\\seeder, and installs the npm packages.
	\\
	\\dev starts the server and Vite. The server reloads the Roc code when you save
	\\a file. The server reads .env only when it starts, so when .env changes, dev
	\\runs `roc check main.roc` and restarts the server if the check passes. If the
	\\app does not compile when dev starts, dev starts the server after you fix it.
	\\
	\\Any other command runs `roc main.roc <COMMAND> [ARGS...]` in the application.
	\\You can run it from any directory of the application. To run an app command
	\\named dev, new or help, put -- before it.

explain : _ -> { code : I32, text : Str }
explain = |problem|
	match problem {
		BadArguments("new", _) => { code: 2, text: "new takes one argument, the directory of the new application.\n\n${usage}" }
		BadArguments(command, _) => { code: 2, text: "${command} takes no arguments.\n\n${usage}" }
		NoApp(dir) => { code: 1, text: "There is no main.roc in ${dir.display()} or in a parent directory. Run this command in a lararoc application." }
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
expect parse(["new"]) == Err(BadArguments("new", []))
expect parse(["new", "a", "b"]) == Err(BadArguments("new", ["a", "b"]))
expect parse(["new", "--force"]) == Err(BadArguments("new", ["--force"]))
expect parse(["dev"]) == Ok(Dev)
expect parse(["dev", "--port=9000"]) == Err(BadArguments("dev", ["--port=9000"]))
expect parse(["route:list"]) == Ok(Forward(["route:list"]))
expect parse(["make:model", "Post", "-m"]) == Ok(Forward(["make:model", "Post", "-m"]))
expect parse(["--", "dev"]) == Ok(Forward(["dev"]))
expect parse(["--", "new", "x"]) == Ok(Forward(["new", "x"]))

expect watched("main.roc")
expect watched("http/handlers/Welcome.roc")
expect watched(".env")
expect !watched(".env.example")
expect !watched("config/.env")
expect !watched("resources/js/app.tsx")
expect !watched("node_modules/pkg/Thing.roc")
expect !watched("storage/app/Cache.roc")
expect !watched("public/build/Thing.roc")
expect !watched("http/node_modules/Thing.roc")
expect !watched(".git/Thing.roc")

expect labelled(Server, [], "Listening on 8000\nGET /\n".to_utf8()) == { lines: ["server | Listening on 8000", "server | GET /"], rest: [] }
expect labelled(Vite, [], "ready\nLoc".to_utf8()) == { lines: ["vite   | ready"], rest: "Loc".to_utf8() }
expect labelled(Vite, "Loc".to_utf8(), "al: http://localhost:5173/\r\n".to_utf8()) == { lines: ["vite   | Local: http://localhost:5173/"], rest: [] }
expect labelled(Server, "par".to_utf8(), "tial".to_utf8()) == { lines: [], rest: "partial".to_utf8() }

expect reaction(Running, [("main.roc", 1), (".env", 1)], [("main.roc", 1), (".env", 1)]) == Wait
expect reaction(Running, [("main.roc", 1), (".env", 1)], [("main.roc", 2), (".env", 1)]) == Wait
expect reaction(Running, [("main.roc", 1), (".env", 1)], [("main.roc", 1), (".env", 2)]) == Restart
expect reaction(Running, [("main.roc", 1)], [("main.roc", 1), (".env", 2)]) == Restart
expect reaction(Stopped, [("main.roc", 1)], [("main.roc", 1)]) == Wait
expect reaction(Stopped, [("main.roc", 1)], [("main.roc", 2)]) == Start
expect reaction(Stopped, [("main.roc", 1)], [("main.roc", 1), ("Notes.roc", 3)]) == Start
expect reaction(Stale, [("main.roc", 1), (".env", 2)], [("main.roc", 2), (".env", 2)]) == Restart
expect reaction(Stale, [("main.roc", 1), (".env", 2)], [("main.roc", 1), (".env", 2)]) == Wait
