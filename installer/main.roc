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
import pf.Stdin
import Signals
import Starter
import Updater

main! : List(OsStr.OsStr) => Try({}, [Exit(I32)])
main! = |raw| {
	outcome = match parse(raw.map(OsStr.display)) {
		Ok(Help) => Stdout.line!(usage)
		Ok(Version) => Stdout.line!("lararoc ${Starter.version}")
		Ok(New(dir, id)) => new!(dir, id)
		Ok(Choose) => choose!()
		Ok(Update) => Updater.run!(Starter.roc_version)
		Ok(Dev) => dev!()
		Ok(Build) => build!()
		Ok(SignalsBuild) => signals_build!()
		Ok(SignalsWatch) => signals_watch!()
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

parse : List(Str) -> Try([Help, Version, New(Str, Str), Choose, Update, Dev, Build, SignalsBuild, SignalsWatch, Forward(List(Str))], [BadArguments(Str, List(Str))])
parse = |args|
	match args {
		[] | ["help"] | ["--help"] | ["-h"] => Ok(Help)
		["new"] => Ok(Choose)
		["new", dir, option] if valid_dir(dir) and option.starts_with("--kit=") and option != "--kit=" => Ok(New(dir.drop_suffix("/"), option.drop_prefix("--kit=")))
		["new", dir, "--kit", id] if valid_dir(dir) and !id.is_empty() => Ok(New(dir.drop_suffix("/"), id))
		["new", dir] if valid_dir(dir) => Ok(New(dir.drop_suffix("/"), "inertia-react"))
		["new", .. as extra] => Err(BadArguments("new", extra))
		["version"] => Ok(Version)
		["update"] => Ok(Update)
		["update", .. as extra] => Err(BadArguments("update", extra))
		["build"] => Ok(Build)
		["signals:build"] => Ok(SignalsBuild)
		["signals:watch"] => Ok(SignalsWatch)
		[command, .. as extra] if ["version", "build", "signals:build", "signals:watch"].contains(command) => Err(BadArguments(command, extra))
		["dev"] => Ok(Dev)
		["dev", .. as extra] => Err(BadArguments("dev", extra))
		["--", .. as command] => Ok(Forward(command))
		command => Ok(Forward(command))
	}

build! : () => Try({}, _)
build! = || {
	root = app_root!()?
	Cmd.new("roc").args(["check", "main.roc"]).cwd(root).inherit_stdio().call!()?
	Cmd.new("roc").args(["build", "main.roc", "--output=app"]).cwd(root).inherit_stdio().call!()?
	if root.join("vite.config.ts").is_file!() ?? False {
		Cmd.new("npm").args(["run", "build"]).cwd(root).inherit_stdio().call!()?
	}
	if Signals.present!(root) {
		Signals.package!(root)?
	}
	Stdout.line!("Built app")?
	Ok({})
}

signals_build! : () => Try({}, _)
signals_build! = || Signals.build!(app_root!()?)

signals_watch! : () => Try({}, _)
signals_watch! = || Signals.watch!(app_root!()?, |frontend| scan!(frontend, "", Signals.watched))

valid_dir : Str -> Bool
valid_dir = |dir| !dir.trim().drop_suffix("/").is_empty() and !dir.starts_with("-")

choose! : () => Try({}, _)
choose! = || {
	Stdout.line!("Choose a starter kit:")?
	var $number = 0.U64
	for kit in Starter.kits {
		$number = $number + 1
		Stdout.line!("${$number.to_str()}. ${kit.name} (${kit.id})\n   ${kit.description}")?
	}
	Stdout.line!("Kit number?")?
	input = Stdin.line!()?.trim()
	number = U64.from_str(input) ?? return Err(InvalidChoice)
	if number == 0 {
		return Err(InvalidChoice)
	}
	kit = Starter.kits.get(number - 1) ?? return Err(InvalidChoice)
	Stdout.line!("Destination directory?")?
	dir = Stdin.line!()?.trim().drop_suffix("/")
	if !valid_dir(dir) {
		return Err(InvalidDirectory)
	}
	Stdout.line!("Create ${kit.name} in ${dir}? [y/N]")?
	match Stdin.line!()?.trim() {
		"y" | "Y" | "yes" | "Yes" => new!(dir, kit.id)
		_ => Err(Cancelled)
	}
}

new! : Str, Str => Try({}, _)
new! = |dir, id| {
	kit = Starter.kits.find_first(|item| item.id == id) ?? return Err(UnknownKit(id))
	if !Cmd.check_available!("roc") {
		return Err(NoRoc)
	}
	if Path.exists!(Path.utf8(dir))? {
		return Err(DirExists(dir))
	}
	root = Path.utf8(dir)
	match root.parent() {
		Ok(parent) if !parent.display().is_empty() => Path.create_all!(parent)?
		_ => {}
	}
	Path.create_dir!(root)?
	for file in kit.files {
		target = "${dir}/${file.path}"
		Path.create_all!(Path.utf8(Str.join_with(target.split_on("/").drop_last(1), "/")))?
		Path.write_bytes!(Path.utf8(target), file.bytes)?
	}
	if kit.files.any(|file| file.path == ".env.example") {
		Path.copy!(Path.utf8("${dir}/.env.example"), Path.utf8("${dir}/.env"))?
	}
	Stdout.line!("Created ${dir} from lararoc ${Starter.version}.\n")?

	installed = Cmd.new("roc").arg("version").capture!()?.trim()
	if installed != "Roc compiler version ${Starter.roc_version}" {
		Stderr.line!("Warning: this release pins Roc ${Starter.roc_version}, and `roc version` gives \"${installed}\". The next steps can fail.\n")?
	}

	needs_npm = kit.setup.contains(["npm", "install"])
	if needs_npm and !Cmd.check_available!("npm") {
		Stderr.line!("Warning: npm is not installed. Install Node, then run `npm install` in ${dir}.")?
		run_steps!(dir, kit.setup.keep_if(|step| step != ["npm", "install"]))?
	} else {
		run_steps!(dir, kit.setup)?
	}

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
			# The CLI on PATH may be older than the installer creating this app.
			if step == ["roc", "run", "lararoc", "signals:build"] {
				match Signals.build!(Path.utf8(dir)) {
					Ok({}) => return run_steps!(dir, rest)
					Err(problem) => {
						Stdout.line!(Str.inspect(problem))?
						return Err(SetupFailed({ dir, failed: step, rest }))
					}
				}
			}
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

## The Signals frontend has its own main.roc inside the server app.
app_root! : () => Try(Path.Path, [NoApp(Path.Path), CwdUnavailable])
app_root! = || {
	cwd = Env.cwd!()?
	for dir in cwd.ancestors() {
		if dir.join("main.roc").is_file!() ?? False {
			if (dir.filename() ?? dir).display() == "frontend" {
				parent = dir.parent() ?? dir
				if Signals.present!(parent) and (parent.join("main.roc").is_file!() ?? False) {
					return Ok(parent)
				}
			}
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

Tracked : { name : Str, label : Str, process : Process }

## `stale_env` is True while the server runs with an older .env, because the check failed when .env changed.
DevState : { root : Path.Path, server : Tracked, dev_processes : List(Tracked), snapshot : Snapshot, stale_env : Bool, polled : Monotonic.Monotonic }

dev! : () => Try({}, _)
dev! = || {
	root = app_root!()?
	listed = match root.join("Procfile.dev").read_utf8!() {
		Ok(text) => procfile(text)?
		Err(PathErr(NotFound, _)) => []
		Err(problem) => return Err(problem)
	}
	Signal.catch!([Interrupt])?

	padded = labels(["server"].concat(listed.map(|process| process.name)))
	server = { name: "server", label: padded.first() ?? "server", process: Stopped }
	var $state = { root, server, dev_processes: [], snapshot: snapshot!(root), stale_env: False, polled: Monotonic.now!() }

	# Every early exit must still reach the cleanup below, because Ctrl-C in the terminal does not reach the children's process groups.
	var $outcome = Ok({})
	for (process, label) in List.map2(listed, padded.drop_first(1), |process, label| (process, label)) {
		match start!(root, "sh", ["-c", process.command]) {
			Ok(child) => {
				$state = { ..$state, dev_processes: $state.dev_processes.append({ name: process.name, label, process: Running(child, []) }) }
			}
			Err(problem) => {
				$outcome = Err(problem)
				break
			}
		}
	}
	if $outcome.is_ok() {
		match first_server!(root) {
			Ok(process) => {
				$state = { ..$state, server: { ..server, process } }
			}
			Err(problem) => {
				$outcome = Err(problem)
			}
		}
	}
	while $outcome.is_ok() {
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
	for tracked in [$state.server].concat($state.dev_processes) {
		match stop!(tracked.process) {
			Ok({}) => {}
			Err(problem) => if $outcome.is_ok() {
				$outcome = Err(problem)
			}
		}
	}
	$outcome
}

## The server starts only if the app passes the check.
first_server! : Path.Path => Try(Process, _)
first_server! = |root| if (check!(root)?) serve!(root) else Ok(Stopped)

tick! : DevState => Try(DevState, _)
tick! = |state| {
	server = drain!(state.server)?
	var $dev_processes = []
	for tracked in state.dev_processes {
		$dev_processes = $dev_processes.append(drain!(tracked)?)
	}
	Sleep.millis!(50)?
	if state.polled.elapsed!().to_millis() < 300 {
		return Ok({ ..state, server, dev_processes: $dev_processes })
	}
	snapshot = snapshot!(state.root)
	next = { ..state, server, dev_processes: $dev_processes, snapshot, polled: Monotonic.now!() }
	running = match server.process {
		Running(_, _) => if (state.stale_env) Stale else Running
		Stopped => Stopped
	}
	match reaction(running, state.snapshot, snapshot) {
		Wait => Ok(next)
		Start =>
			if check!(state.root)? {
				Ok({ ..next, server: { ..server, process: serve!(state.root)? }, stale_env: False })
			} else {
				Ok(next)
			}
		Restart =>
			if check!(state.root)? {
				stop!(server.process)?
				Stdout.line!("Restarting the server, because .env changed.")?
				Ok({ ..next, server: { ..server, process: serve!(state.root)? }, stale_env: False })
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
			Running => if (env(before) == env(after)) Wait else Restart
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
drain! : Tracked => Try(Tracked, _)
drain! = |tracked| {
	{ name, label, process } = tracked
	match process {
		Stopped => Ok(tracked)
		Running(child, pending) => {
			var $rest = pending
			while True {
				match child.read!(Duration.zero) {
					Ok(Stdout(chunk)) | Ok(Stderr(chunk)) => {
						out = labelled(label, $rest, chunk)
						for line in out.lines {
							Stdout.line!(line)?
						}
						$rest = out.rest
					}
					Err(CmdErr(IOErr(TimedOut))) => return Ok({ ..tracked, process: Running(child, $rest) })
					Err(EndOfInput) => break
					Err(problem) => return Err(problem)
				}
			}
			if !$rest.is_empty() {
				for line in labelled(label, $rest, ['\n']).lines {
					Stdout.line!(line)?
				}
			}
			status = child.wait!()?.status
			ended = match status {
				Exited(code) => "exit code ${code.to_str()}"
				Signaled(signal) => "signal ${signal.to_str()}"
			}
			if name == "server" {
				Stderr.line!("The server stopped with ${ended}. dev starts it again when a file changes.")?
			} else {
				Stderr.line!("${name} stopped with ${ended}. dev does not start it again.")?
			}
			Ok({ ..tracked, process: Stopped })
		}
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
snapshot! = |root| scan!(root, "", watched)

scan! : Path.Path, Str, (Str -> Bool) => Snapshot
scan! = |root, dir, include| {
	entries = (if (dir.is_empty()) root else root.join(dir)).list!() ?? []
	var $found = []
	for entry in entries {
		name = (entry.filename() ?? entry).display()
		path = if (dir.is_empty()) name else "${dir}/${name}"
		if include(path) {
			match entry.time_modified!() {
				Ok(time) => {
					$found = $found.append((path, time.to_nanos_since_epoch()))
				}
				Err(_) => {}
			}
		} else if !skipped_dir(name) and (entry.is_dir!() ?? False) {
			$found = $found.concat(scan!(root, path, include))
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
labelled : Str, List(U8), List(U8) -> { lines : List(Str), rest : List(U8) }
labelled = |label, rest, chunk| {
	parts = rest.concat(chunk).split_on('\n')
	lines = parts.drop_last(1).map(|line| "${label} | ${Str.from_utf8_lossy(line).drop_suffix("\r")}")
	{ lines, rest: parts.last() ?? [] }
}

DevProcess : { name : Str, command : Str }

ProcfileErr : [BadProcfile({ line : U64, problem : [NoColon, BadName(Str), NoCommand(Str), ReservedName, DuplicateName(Str)] })]

## Skips blank lines and `#` lines, and fails at the first bad line, so dev starts nothing from a broken file.
procfile : Str -> Try(List(DevProcess), ProcfileErr)
procfile = |text| {
	var $found = []
	var $number = 0
	for raw in text.split_on("\n") {
		$number = $number + 1
		line = raw.trim()
		if !(line.is_empty() or line.starts_with("#")) {
			match line.split_first(":") {
				Ok({ before, after }) => {
					name = before.trim()
					command = after.trim()
					bad = |problem| Err(BadProcfile({ line: $number, problem }))
					if !valid_name(name) {
						return bad(BadName(name))
					} else if name == "server" {
						return bad(ReservedName)
					} else if $found.any(|process| process.name == name) {
						return bad(DuplicateName(name))
					} else if command.is_empty() {
						return bad(NoCommand(name))
					}
					$found = $found.append({ name, command })
				}
				Err(_) => return Err(BadProcfile({ line: $number, problem: NoColon }))
			}
		}
	}
	Ok($found)
}

## Each name padded to the longest, so the output stays in columns.
labels : List(Str) -> List(Str)
labels = |names| {
	width = names.map(Str.count_utf8_bytes).max() ?? 0
	names.map(|name| name.concat(" ".repeat(width - name.count_utf8_bytes())))
}

## ASCII only, because `labels` pads by byte count.
valid_name : Str -> Bool
valid_name = |name| {
	allowed = |byte| (byte >= 'a' and byte <= 'z') or (byte >= 'A' and byte <= 'Z') or (byte >= '0' and byte <= '9') or byte == '-' or byte == '_'
	!name.is_empty() and name.to_utf8().all(allowed)
}

next_steps : Str -> Str
next_steps = |dir|
	\\
	\\Start the development server:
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
	\\  roc run lararoc new
	\\  roc run lararoc new <DIR> [--kit=<ID> | --kit <ID>]
	\\  roc run lararoc version
	\\  roc run lararoc update
	\\  roc run lararoc dev
	\\  roc run lararoc build
	\\  roc run lararoc signals:build
	\\  roc run lararoc signals:watch
	\\  roc run lararoc [--] <COMMAND> [ARGS...]
	\\
	\\Run new to choose a starter kit and a new directory. With DIR alone, new
	\\uses inertia-react.
	\\Available kits: ${Str.join_with(Starter.kits.map(|kit| kit.id), ", ")}

	\\
	\\version prints the installed lararoc CLI version.
	\\update installs the latest stable lararoc CLI. Existing apps keep their platform.
	\\
	\\build compiles the server and builds the Vite or Signals frontend.
	\\signals:build builds only the Signals frontend. signals:watch rebuilds
	\\it when a frontend file changes.
	\\
	\\dev starts the server and each process in Procfile.dev, and puts the name of
	\\each process before its output. Each line of Procfile.dev is `name: command`.
	\\dev reads Procfile.dev only when it starts, and does not start a process again
	\\after it stops. The name `server` is reserved.
	\\
	\\The server reloads the Roc code when you save a file. The server reads .env
	\\only when it starts, so when .env changes, dev runs `roc check main.roc` and
	\\restarts the server if the check passes. If the app does not compile when dev
	\\starts, dev starts the server after you fix it.
	\\
	\\Any other command runs `roc main.roc <COMMAND> [ARGS...]` in the application.
	\\You can run it from any directory of the application. To run an app command
	\\with the same name as a CLI command, put -- before it.

explain : _ -> { code : I32, text : Str }
explain = |problem|
	match problem {
		BadArguments("new", _) => { code: 2, text: "Invalid arguments for new.\n\n${usage}" }
		BadArguments(command, _) => { code: 2, text: "${command} takes no arguments.\n\n${usage}" }
		UnknownKit(id) => { code: 2, text: "Unknown kit '${id}'. Choose from ${Str.join_with(Starter.kits.map(|kit| kit.id), ", ")}." }
		InvalidChoice => { code: 2, text: "Enter a kit number from the list." }
		InvalidDirectory => { code: 2, text: "Enter a directory name." }
		EndOfInput | Cancelled => { code: 1, text: "Cancelled. No files created." }
		BuildFailed(text) | UpdateFailed(text) => { code: 1, text }
		NoApp(dir) => { code: 1, text: "There is no main.roc in ${dir.display()} or in a parent directory. Run this command in a lararoc application." }
		NoRoc => { code: 1, text: "roc is not on your PATH. new runs `roc main.roc` in the new application, so it needs roc." }
		DirExists(dir) => { code: 1, text: "${dir} already exists, so new changed nothing. Choose a new directory." }
		SetupFailed({ dir, failed, rest }) => {
			commands = [failed].concat(rest).map(|step| "  ${Str.join_with(step, " ")}")
			{ code: 1, text: "\n`${Str.join_with(failed, " ")}` failed. The application is in ${dir}. Read the error above, fix the problem, then run these commands in ${dir}:\n\n${Str.join_with(commands, "\n")}" }
		}
		BadProcfile({ line, problem: kind }) => {
			reason = match kind {
				NoColon => "the line has no `:`. Write each line as `name: command`."
				BadName("") => "the name is empty."
				BadName(name) => "the name `${name}` has a character that is not a letter, a digit, `-` or `_`."
				NoCommand(name) => "`${name}` has no command."
				ReservedName => "the name `server` is reserved, because dev starts the server itself."
				DuplicateName(name) => "an earlier line also has the name `${name}`."
			}
			{ code: 1, text: "Procfile.dev, line ${line.to_str()}: ${reason} dev started no process." }
		}
		other => { code: 1, text: Str.inspect(other) }
	}

expect parse([]) == Ok(Help)
expect parse(["version", "extra"]) == Err(BadArguments("version", ["extra"]))
expect parse(["--", "version"]) == Ok(Forward(["version"]))
expect parse(["update"]) == Ok(Update)
expect parse(["update", "now"]) == Err(BadArguments("update", ["now"]))
expect parse(["--", "update"]) == Ok(Forward(["update"]))
expect parse(["new", "my-app/"]) == Ok(New("my-app", "inertia-react"))
expect parse(["new", "my-app/", "--kit=inertia-react"]) == Ok(New("my-app", "inertia-react"))
expect parse(["new", "app", "--kit=roc-signals"]) == Ok(New("app", "roc-signals"))
expect parse(["new", "app", "--kit", "roc-signals"]) == Ok(New("app", "roc-signals"))
expect parse(["new", "app", "--kit="]) == Err(BadArguments("new", ["app", "--kit="]))
expect parse(["new", "app", "--signals"]) == Err(BadArguments("new", ["app", "--signals"]))
expect parse(["new", "app", "--inertia"]) == Err(BadArguments("new", ["app", "--inertia"]))
expect parse(["new"]) == Ok(Choose)
expect parse(["new", "app", "--kit", "third"]) == Ok(New("app", "third"))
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

expect labelled("server", [], "Listening on 8000\nGET /\n".to_utf8()) == { lines: ["server | Listening on 8000", "server | GET /"], rest: [] }
expect labelled("vite  ", [], "ready\nLoc".to_utf8()) == { lines: ["vite   | ready"], rest: "Loc".to_utf8() }
expect labelled("vite  ", "Loc".to_utf8(), "al: http://localhost:5173/\r\n".to_utf8()) == { lines: ["vite   | Local: http://localhost:5173/"], rest: [] }
expect labelled("server", "par".to_utf8(), "tial".to_utf8()) == { lines: [], rest: "partial".to_utf8() }

expect reaction(Running, [("main.roc", 1), (".env", 1)], [("main.roc", 1), (".env", 1)]) == Wait
expect reaction(Running, [("main.roc", 1), (".env", 1)], [("main.roc", 2), (".env", 1)]) == Wait
expect reaction(Running, [("main.roc", 1), (".env", 1)], [("main.roc", 1), (".env", 2)]) == Restart
expect reaction(Running, [("main.roc", 1)], [("main.roc", 1), (".env", 2)]) == Restart
expect reaction(Stopped, [("main.roc", 1)], [("main.roc", 1)]) == Wait
expect reaction(Stopped, [("main.roc", 1)], [("main.roc", 2)]) == Start
expect reaction(Stopped, [("main.roc", 1)], [("main.roc", 1), ("Notes.roc", 3)]) == Start
expect reaction(Stale, [("main.roc", 1), (".env", 2)], [("main.roc", 2), (".env", 2)]) == Restart
expect reaction(Stale, [("main.roc", 1), (".env", 2)], [("main.roc", 1), (".env", 2)]) == Wait

expect procfile("vite: npm run dev:vite\n") == Ok([{ name: "vite", command: "npm run dev:vite" }])
expect procfile("# vite: npm run dev\n\n  \nworker: roc main.roc queue:work\r\n") == Ok([{ name: "worker", command: "roc main.roc queue:work" }])
expect procfile("# dev processes\nvite npm run build\n") == Err(BadProcfile({ line: 2, problem: NoColon }))
expect procfile(": npm run dev:vite\n") == Err(BadProcfile({ line: 1, problem: BadName("") }))
expect procfile("vite npm run dev:vite\n") == Err(BadProcfile({ line: 1, problem: BadName("vite npm run dev") }))
expect procfile("queue.work: roc main.roc queue:work\n") == Err(BadProcfile({ line: 1, problem: BadName("queue.work") }))
expect procfile("Vite_2-dev: npm run dev:vite\n") == Ok([{ name: "Vite_2-dev", command: "npm run dev:vite" }])
expect procfile("vite:  \n") == Err(BadProcfile({ line: 1, problem: NoCommand("vite") }))
expect procfile("vite: npm run dev:vite\nserver: roc main.roc serve\n") == Err(BadProcfile({ line: 2, problem: ReservedName }))
expect procfile("vite: npm run dev:vite\n\nvite: npx vite\n") == Err(BadProcfile({ line: 3, problem: DuplicateName("vite") }))

expect labels(["server"]) == ["server"]
expect labels(["server", "vite"]) == ["server", "vite  "]
expect labels(["server", "vite", "queue-worker"]) == ["server      ", "vite        ", "queue-worker"]

expect parse(["signals:watch"]) == Ok(SignalsWatch)
expect parse(["signals:watch", "extra"]) == Err(BadArguments("signals:watch", ["extra"]))
expect parse(["build"]) == Ok(Build)
expect parse(["build", "extra"]) == Err(BadArguments("build", ["extra"]))
expect parse(["--", "build"]) == Ok(Forward(["build"]))
