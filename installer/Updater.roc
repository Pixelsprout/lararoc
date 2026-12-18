import pf.Cmd
import pf.Env
import pf.Http
import pf.OsStr
import pf.Path
import pf.Stdout
import pf.System

Updater := [].{
	run! : Str => Try({}, _)
	run! = |compiler| {
		installed = Cmd.new("roc").arg("version").capture!()?.trim()
		if installed != "Roc compiler version ${compiler}" {
			return Err(UpdateFailed("This installer needs Roc ${compiler}. Check the roc command on your PATH."))
		}
		install!(compiler, latest!()?)
	}

	install! : Str, Release => Try({}, _)
	install! = |compiler, release| {
		url = installer_url(release)?
		base = install_root!()?.join(compiler)
		current = base.join("lararoc")
		manifest = current.join("install.manifest").read_utf8!() ?? return Err(UpdateFailed("Cannot read the lararoc installation in ${current.display()}. To install it, run: roc install lararoc ${url}"))
		old = installed_url(manifest)
		if !old.starts_with("https://github.com/Pixelsprout/lararoc/releases/download/") {
			return Err(UpdateFailed("The lararoc name belongs to a different installation. No files changed."))
		}
		if old == url {
			Stdout.line!("lararoc ${release.tag_name} is already installed.")?
			return Ok({})
		}

		stage = base.join(".lararoc-update")
		stage.create_dir!() ? |_| UpdateFailed("Cannot create ${stage.display()}. Check for another update or an interrupted installation.")
		backup = base.join(".lararoc-before-${release.tag_name}")
		result = switch!(stage, compiler, url, current, backup)
		stage.delete_all!() ?? {}
		result?
		Stdout.line!("Updated lararoc to ${release.tag_name}. Previous installation: ${backup.display()}")?
		Ok({})
	}
}

Release : { tag_name : Str, assets : List({ name : Str }) }

# Roc 0.1.0 uses a length-prefixed URL in version 2 of its install manifest.
installed_url : Str -> Str
installed_url = |manifest| {
	if !manifest.starts_with("roc-install-manifest 2\nkind executable\n") {
		return ""
	}
	line = manifest.split_on("\n").get(2) ?? return ""
	{ before, after } = line.split_first(":") ?? return ""
	if (before == "url ${after.count_utf8_bytes().to_str()}") after else ""
}

switch! : Path.Path, Str, Str, Path.Path, Path.Path => Try({}, [UpdateFailed(Str)])
switch! = |stage, compiler, url, current, backup| {
	prepare!(stage, compiler, url)?
	if backup.exists!() ?? Bool.True {
		return Err(UpdateFailed("Cannot back up lararoc. Check ${backup.display()}."))
	}
	current.rename!(backup) ? |_| UpdateFailed("Could not back up lararoc to ${backup.display()}. The current installation is unchanged.")
	match stage.join(compiler).join("lararoc").rename!(current) {
		Ok({}) => Ok({})
		Err(_) => {
			backup.rename!(current) ? |_| UpdateFailed("Restore the previous installation from ${backup.display()} to ${current.display()}.")
			Err(UpdateFailed("Could not activate the update. Restored the previous installation."))
		}
	}
}

latest! : () => Try(Release, _)
latest! = || {
	response = match Http.get_utf8!("https://api.github.com/repos/Pixelsprout/lararoc/releases/latest", {}) {
		Ok(body) => body
		Err(Interrupted) => return Err(Interrupted)
		Err(_) => {
			# curl supports HTTPS proxies that basic-cli cannot use.
			Cmd.new("curl").args(["-q", "-fsS", "--max-time", "30", "https://api.github.com/repos/Pixelsprout/lararoc/releases/latest"]).capture!() ? |_| UpdateFailed("Could not fetch the latest lararoc release from GitHub.")
		}
	}
	release = Json.parse(response) ? |_| UpdateFailed("GitHub did not return a lararoc release. Try again later.")
	Ok(release)
}

installer_url : Release -> Try(Str, [UpdateFailed(Str)])
installer_url = |release| {
	tag = release.tag_name
	valid = |part| !part.is_empty() and part.to_utf8().all(|b| b >= '0' and b <= '9')
	parts = tag.split_on(".")
	if parts.len() != 3 or !parts.all(valid) {
		return Err(UpdateFailed("Expected a stable lararoc release."))
	}
	match release.assets.map(|asset| asset.name).keep_if(|name| name.starts_with("installer-") and name.ends_with(".tar.zst")) {
		[name] => {
			hash = name.drop_prefix("installer-").drop_suffix(".tar.zst")
			if hash.count_utf8_bytes() < 32 or hash.count_utf8_bytes() > 44 or !hash.to_utf8().all(|b| "123456789ABCDEFGHJKLMNPQRSTUVWXYZabcdefghijkmnopqrstuvwxyz".to_utf8().contains(b)) {
				return Err(UpdateFailed("Invalid installer hash."))
			}
			Ok("https://github.com/Pixelsprout/lararoc/releases/download/${tag}/${name}")
		}
		_ => Err(UpdateFailed("Expected one installer bundle in release ${tag}."))
	}
}

install_root! : () => Try(Path.Path, _)
install_root! = || {
	root = Env.var_str!("ROC_INSTALL_DIR") ?? ""
	if !root.is_empty() {
		return Ok(Path.utf8(root))
	}
	data = Env.var_str!("XDG_DATA_HOME") ?? ""
	if !data.is_empty() {
		return Ok(Path.utf8(data).join("roc"))
	}
	home = Env.var_str!("HOME") ?? ""
	if home.is_empty() {
		return Err(UpdateFailed("Set HOME or ROC_INSTALL_DIR before updating lararoc."))
	}
	match System.target!().os() {
		MacOS(_) => Ok(Path.utf8(home).join("Library/Application Support/roc"))
		Linux(_) => Ok(Path.utf8(home).join(".local/share/roc"))
		_ => Err(UpdateFailed("Unsupported operating system."))
	}
}

prepare! : Path.Path, Str, Str => Try({}, [UpdateFailed(Str)])
prepare! = |stage, compiler, url| {
	install = Cmd.new("roc").args(["install", "lararoc", OsStr.from_str(url)]).env("ROC_INSTALL_DIR", OsStr.from_str(stage.display()))
	install.call!() ? |_| UpdateFailed("Could not install ${url}. The current installation is unchanged.")
	entry = stage.join(compiler).join("lararoc")
	starter = entry.join("source/Starter.roc").read_utf8!() ? |_| UpdateFailed("Could not verify the new installer.")
	if !starter.split_on("\n").any(|line| line.trim() == "roc_version = \"${compiler}\"") {
		return Err(UpdateFailed("The new installer requires another Roc version. Follow the installation guide."))
	}
	_ = Cmd.new("roc").args(["run", "lararoc", "help"]).env("ROC_INSTALL_DIR", OsStr.from_str(stage.display())).capture!() ? |_| UpdateFailed("The new installer did not start. The current installation is unchanged.")
	Ok({})
}

expect {
	installer = { name: "installer-2R4sMhnQmm1Q1eswufnGw2zM9YL5K87Q3xH2j3cDFxEn.tar.zst" }
	release = { tag_name: "0.3.0", assets: [{ name: "platform.tar.zst" }, installer] }
	installer_url(release) == Ok("https://github.com/Pixelsprout/lararoc/releases/download/0.3.0/installer-2R4sMhnQmm1Q1eswufnGw2zM9YL5K87Q3xH2j3cDFxEn.tar.zst")
}

expect installer_url({ tag_name: "0.4.0", assets: [] }).is_err()
expect installer_url({ tag_name: "0.4.0", assets: [{ name: "installer-a.tar.zst" }, { name: "installer-b.tar.zst" }] }).is_err()
expect installer_url({ tag_name: "0.4.0", assets: [{ name: "installer-../bad.tar.zst" }] }).is_err()
expect installed_url("roc-install-manifest 2\nkind executable\nurl 3:abc\n") == "abc"
expect installed_url("roc-install-manifest 2\nkind executable\nurl 3:abcdef\n") == ""
