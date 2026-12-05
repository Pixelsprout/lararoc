# Link `laravel-rust` into a Roc app on arm64 macOS

Date: 2026-12-04. Ticket: "Link Laravel Rust into a Roc app".

## Answer

Yes. A Rust host that depends on `laravel-rust` links into a Roc app with the direct Roc link.
The platform must ship a `macos-sysroot` directory that holds stub files for two frameworks.
The `output: Archive` route is not necessary.

All results below are verified by experiment with Roc 0.1.0, rustc 1.100.1, and `laravel-rust` 0.1.5 on arm64 macOS.

## What the experiment did

- The host is a copy of `roc-platform-template-rust` 1.3.0 with one added dependency.
- The dependency is `laravel-rust = { version = "0.1", features = ["database-sqlite", "redis", "sqs"] }`. This is the feature set of `example-app`.
- The host calls `roc_main` first. Then it calls `Application::configure().with_routing(|r, _| { r.health("/up"); }).run()`.
- The app is the template's `hello_world` example. It contains no Rust.

## Results

| Step | Result |
| --- | --- |
| `cargo build --release --lib` | Pass. 82 s from a warm registry. `libhost.a` is 416 MB. |
| `roc build`, no sysroot | Fail. 20+ undefined symbols, all `CF*`, `kCF*`, or `Sec*`. |
| `roc build`, sysroot from `MacOSX26.5.sdk` | Pass. The link takes 0.3 s to 0.6 s. The binary is 35 MB. |
| `roc build --opt=speed`, same sysroot | Pass. |
| `roc app.roc <args>` (build and run) | Pass. |
| `./app route:list` | Pass. The Roc app printed its line, then Laravel printed the route table. |
| `./app serve --port 8791`, then `GET /up` | Pass. HTTP 200 with the Laravel health page. |
| `roc build`, sysroot from `MacOSX27.2.sdk` | Fail. Roc's linker rejects the `.tbd` files: "unknown architecture" (`arm64e.x1-macos`). |

The undefined symbols come from `rustls-platform-verifier`, `rustls-native-certs`, and `security-framework`.
No other system library is missing. The bundled SQLite and `ring` link without extra inputs.

The linked binary depends on three dynamic libraries only: `Security`, `CoreFoundation`, and `libSystem.B.dylib`.

## How the sysroot works

Roc looks for `<inputs_dir>/macos-sysroot/usr/lib/libSystem.tbd`.
If the file exists, Roc passes the directory as `-syslibroot`.
Roc then adds `-framework <Name>` for each `System/Library/Frameworks/<Name>.framework/<Name>.tbd` in the directory.
Source: `src/cli/linker.zig` in the Roc 0.1.0 source, functions `findPlatformSysroot` and `discoverAndLinkFrameworks`.

The platform header needs no change. The `targets` section stays `arm64mac: { inputs: ["libhost.a", app] }`.

Minimum content of the sysroot (1.2 MB):

- `usr/lib/libSystem.tbd`
- `usr/lib/system/` (47 files; `libSystem.tbd` re-exports them)
- `usr/lib/libobjc.A.tbd` (`CoreFoundation.tbd` re-exports it)
- `System/Library/Frameworks/CoreFoundation.framework/CoreFoundation.tbd`
- `System/Library/Frameworks/Security.framework/Security.tbd`

## Working build steps

1. Add `laravel-rust` to the host `Cargo.toml`. Keep `crate-type = ["staticlib"]`, `lto = true`, and `panic = "abort"`.
2. Run `cargo build --release --lib`.
3. Copy `target/release/libhost.a` to `platform/targets/arm64mac/libhost.a`.
4. Make the sysroot one time with the script below. Use `MacOSX26.5.sdk`, not `MacOSX27.2.sdk`.
5. Run `roc build app/main.roc`, or `roc app/main.roc`.

```sh
#!/bin/sh
# Usage: make-sysroot.sh <sdk-dir> <platform-targets-dir>
set -eu
SDK=$1; R=$2/macos-sysroot
rm -rf "$R"; mkdir -p "$R/usr/lib" "$R/System/Library/Frameworks"
cp "$SDK/usr/lib/libSystem.tbd" "$SDK/usr/lib/libobjc.A.tbd" "$R/usr/lib/"
cp -R "$SDK/usr/lib/system" "$R/usr/lib/system"
for f in CoreFoundation Security; do
  mkdir -p "$R/System/Library/Frameworks/$f.framework"
  cp -L "$SDK/System/Library/Frameworks/$f.framework/$f.tbd" "$R/System/Library/Frameworks/$f.framework/"
done
```

Example: `make-sysroot.sh /Library/Developer/CommandLineTools/SDKs/MacOSX26.5.sdk platform/targets`.

## Facts that later tickets depend on

- **Argv.** `Application::run()` reads the process arguments. `./app route:list` and `roc app.roc route:list` both work. `roc app.roc -- route:list` fails, because the `--` reaches Laravel as an argument.
- **Order of control.** The host can call into Roc before it gives control to `Application::run()`. Both ran in one process.
- **Rebuild cost.** A change to the Roc app needs only the Roc link (less than 1 s). A change to the host needs the cargo build.
- **Archive size.** `libhost.a` is 416 MB. A platform that ships a prebuilt host must consider this size. Packaging is out of scope for this map.
- **SDK source.** The sysroot files are copies of Apple SDK stub files. A build script that copies them from the local SDK avoids redistribution.
- **Not tested.** No TLS request ran, so the `Security` calls are linked but not exercised. No database, Redis, or SQS call ran.

## Risks

1. **SDK format drift.** Roc 0.1.0 cannot read the `.tbd` files of `MacOSX27.2.sdk`. The build script must select an SDK that Roc can read, or the platform must commit the stub files.
2. **New framework dependencies.** A later `laravel-rust` version or feature can add a framework. The link then fails with undefined symbols until the sysroot gains the stub.
