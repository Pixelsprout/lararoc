import pf.Cmd
import pf.Path
import pf.Sleep
import pf.Stderr
import pf.Stdout

Signals := [].{
	present! : Path.Path => Bool
	present! = |root| root.join("vendor/roc-signals").is_dir!() ?? False

	watched : Str -> Bool
	watched = |path| path.ends_with(".roc") or path.ends_with(".mjs") or path == "signals.css"

	watch! : Path.Path, (Path.Path => List((Str, I128))) => Try({}, _)
	watch! = |root, snapshot!| {
		if !present!(root) {
			return Err(BuildFailed("Run signals:watch in a Roc Signals app."))
		}
		var $last = None
		while True {
			files = snapshot!(root.join("frontend"))
			if $last != Some(files) {
				$last = Some(files)
				match build!(root) {
					Ok({}) => {}
					Err(Interrupted) => return Err(Interrupted)
					Err(problem) => Stderr.line!("Build failed: ${Str.inspect(problem)}. Edit a frontend file to retry.")?
				}
			}
			Sleep.millis!(300)?
		}
	}

	package! : Path.Path => Try({}, _)
	package! = |root| {
		build!(root)?
		Cmd.new("tar").args(["czf", "signals.tar.gz", "app", "public/signals"]).cwd(root).inherit_stdio().call!()?
		Stdout.line!("Built signals.tar.gz")?
		Ok({})
	}

	build! : Path.Path => Try({}, _)
	build! = |root| {
		vendor = root.join("vendor/roc-signals")
		var $versions = []
		for dir in vendor.list!() ?? [] {
			if dir.join("runtime.mjs").is_file!() ?? False {
				$versions = $versions.append(dir)
			}
		}
		runtime = match $versions {
			[dir] => dir
			_ => return Err(BuildFailed("Keep one runtime version under vendor/roc-signals/."))
		}
		root.join("public").create_all!()?
		root.join(".signals").create_all!()?
		name = Cmd.new("mktemp").args(["-d", ".signals/build.XXXXXXXX"]).cwd(root).capture!()?.trim()
		if !name.starts_with(".signals/build.") or name.split_on("/").len() != 2 {
			return Err(BuildFailed("Could not create a temporary directory under .signals/."))
		}
		stage = root.join(name)
		result = compile!(root, runtime, name)
		stage.delete_all!() ?? {}
		result?
		Stdout.line!("Built public/signals")?
		Ok({})
	}
}

compile! : Path.Path, Path.Path, Str => Try({}, _)
compile! = |root, runtime, build_dir| {
	stage = root.join(build_dir)
	out = stage.join("assets")
	out.create_dir!()?
	Cmd.new("roc").args(["check", "frontend/main.roc"]).cwd(root).inherit_stdio().call!()?
	wasm = "${build_dir}/assets/welcome.wasm"
	Cmd.new("roc").args(["build", "--target=wasm32", "--opt=size", "--specialize=no", "frontend/main.roc", "--output=${wasm}"]).cwd(root).inherit_stdio().call!()?
	for file in runtime.list!()? {
		name = (file.filename() ?? file).display()
		if name.ends_with(".mjs") or name == "LICENSE" or name == "THIRD_PARTY_LICENSES.md" {
			file.copy!(out.join(name))?
		}
	}
	frontend = root.join("frontend")
	frontend.join("signals.css").copy!(out.join("signals.css"))?
	for file in frontend.list!()? {
		name = (file.filename() ?? file).display()
		if name.ends_with(".mjs") {
			file.copy!(out.join(name))?
		}
	}
	target = root.join("public/signals")
	old = stage.join("old")
	exists = target.exists!()?
	if exists {
		target.rename!(old)?
	}
	match out.rename!(target) {
		Ok({}) => Ok({})
		Err(problem) => {
			if exists {
				old.rename!(target)?
			}
			Err(problem)
		}
	}
}
