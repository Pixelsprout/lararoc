# Starter kits

Each directory contains an app and a `kit.json` file. Its directory name becomes the ID for `roc run lararoc new app --kit <id>`. Use lowercase letters, digits and hyphens. Keep the ID stable so scripts continue to work.

Give each kit a unique display name and a short description. The installer runs each optional setup command in the new app directory, in order. Each command lists the program and its arguments. The installer stops on failure and prints the remaining commands.

```json
{
  "name": "My starter",
  "description": "Start with a single page.",
  "setup": [
    ["roc", "main.roc", "key:generate"]
  ]
}
```

Keep the platform reference on the first line of `main.roc`. The release script replaces it with the platform URL. Use `env.example` and `env.testing` for public defaults. The installer adds the leading dots and copies `.env.example` to `.env` before setup. Keep private files out of the kit.

Stage the kit with Git before running `installer/generate.sh`. The generator uses Python 3 and includes only tracked files. It reads the working copy of each file and omits `kit.json`. Run `roc installer/main.roc new` to check the menu. The default platform path works for apps created under `examples/`.

When you change the example app, update the Inertia copy and the shared Signals files. Run `installer/test.sh` to check for differences.

## Update Roc Signals

Keep the platform URL in `roc-signals/frontend/main.roc` and the browser runtime on the same release. Copy the release's `.mjs` files, `LICENSE` and `THIRD_PARTY_LICENSES.md` into `roc-signals/vendor/roc-signals/<version>/`. Remove the previous version so the CLI finds exactly one runtime. The installer runs `roc run lararoc signals:build` directly during setup, even when you run it from a checkout.

Stage the changes before running `installer/test-signals.sh`. The test builds an installer and packages a fresh app with Git and Zig off its path. Run `./build.sh` first if you haven't built the native Host.
