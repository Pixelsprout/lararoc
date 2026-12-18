# Roc Signals

[Roc Signals](https://github.com/lukewilliamboswell/roc-signals) runs your frontend in WebAssembly. You can share Roc types with your handlers and keep [Inertia](inertia.md) pages in the same application. The installer still creates an Inertia application by default.

## Create a Signals application

Install Roc 0.1.0, Git and Zig 0.17.0. With the [installer](installation.md) built from this branch, run these commands.

```shell
roc run lararoc new my-app --kit roc-signals-kit
cd my-app
roc run lararoc dev
```

Open http://localhost:8000 and enter your name. The greeting changes as you type. Edit `frontend/main.roc`, wait for “Built public/signals” and refresh. The first build downloads the pinned Signals source. The shorter `--signals` flag selects the same kit.

## Run the board

The Kanban example shows how to share data with the server. It also needs the standalone Tailwind CSS 4.3.5 CLI. Put `tailwindcss` on your path or set `TAILWINDCSS` to its absolute path. The first build downloads roc-cbor 0.6.3.

In a source checkout, run `./build.sh` from the repository root first. Then start the example with a temporary application key.

```shell
cd examples/signals-app
sh signals.sh
export APP_URL=http://127.0.0.1:8195
export APP_KEY="$(openssl rand -hex 16)"
export DB_CONNECTION=sqlite SESSION_DRIVER=cookie APP_ENV=local
roc main.roc serve --host 127.0.0.1 --port 8195
```

Open http://127.0.0.1:8195. Drag a card into Done. Wait for “Saved to session”, then reload. The card stays in Done. If you change the key, Laravel can no longer read the old session.

## Render a page

A page handler returns a `RocSignals.Page`. The route calls `to_response` just as it does for an Inertia page.

```roc
page! : Request => Try(RocSignals.Page, Laravel.Error)
page! = |_| Ok(RocSignals.render("kanban-v1"))
```

Append `RocSignals.assets` to the web routes. Reserve `/signals/{asset}` and `/signals/fonts/{asset}` for the build. These GET routes take precedence over Laravel's public file fallback. They serve modules, Wasm, CSS and fonts without starting a session. They reject symbolic links and send `Cache-Control: no-store`, so a reload picks up the current build. Keep private files and links out of the entire public directory because Laravel can still serve other paths.

The page includes a `div` for the runtime, a status line and `/signals/bridge.mjs`. Keep the mount element a `div` because the compiled board expects one. The build copies the runtime and compiles Wasm from [the same revision](https://github.com/lukewilliamboswell/roc-signals/tree/b802d85ceba45eed440bc5aef1495a4d650ad3dc/examples/kanban-board). The runtime checks the protocol version and each port's name and kind.

## Move data between Roc programs

A port connects Roc to JavaScript in the browser. The board registers two call ports in `frontend/KanbanApp.roc`. JavaScript supplies their answers in `frontend/bridge.mjs`. A `Wire.Bytes` value reaches JavaScript as a `Uint8Array`, so JavaScript can pass it directly to fetch.

The handler and the browser compile the same `BoardWire.roc`. It defines the board and summary as record aliases, so roc-cbor derives their codecs. A nominal type needs its own format hooks. Keep U64 values in CBOR because a JavaScript number loses precision above 2⁵³ − 1. For a JSON service, use the default media type in `frontend/http.mjs` and a matching JSON port.

1. The bridge requests `GET /board` on the page's origin. The handler returns a CBOR board and an `X-Board-Revision` header.
2. The load port installs the board. The bridge enables editing after the first snapshot and skips the initial write.
3. Each edit sends a complete snapshot to `POST /board` as `application/cbor`. The handler reads `request.bytes!()?` and checks the revision, titles, columns, positions and flags.
4. The handler saves the snapshot in the session. It returns the new revision and a CBOR summary with `Response.bytes`. The browser decodes the summary in Roc.

Only the cards persist. The filter, draft, WIP limit and drag gesture belong to the open page.

## Protect writes

Append `HandleRocSignalsRequests.middleware` to the web group. The example checks `X-Roc-Signals` only on `/board`. The value `kanban-v1` identifies this app's contract. Change it when you make incompatible changes. Keep your usual authentication and authorization checks because any caller can send that header.

The browser sends the session cookie and copies the XSRF cookie into `X-XSRF-TOKEN` on writes. Laravel checks request forgery before the handler runs. The app returns JSON errors for an incompatible version or stale revision (409), oversized snapshot (413), wrong media type (415) or invalid board (422). Framework errors keep Laravel's response format.

The bridge sends writes in order and stops editing after a failed save. Reload to recover the last saved board. A revision detects an old page when the cookie already has a newer revision. Two simultaneous tabs can still overwrite each other. A collaborative board needs server-side storage with atomic revision checks.

The example allows 12 cards, 80 UTF-8 bytes per title, 1,000,000 flags per card, 2,048 request bytes and 1,000 bytes of board JSON in the session. These limits leave space for cookie encryption. Large encodes can also fail on Roc 0.1.0. We have no measured safe threshold.

## Build and test

`Procfile.dev` runs `sh signals.sh watch`. After a frontend or contract change, wait for “Built public/signals” and refresh the page. The script extracts the pinned commit into a temporary directory on each build. To use a local Git clone that contains it, set `SIGNALS_SOURCE` before the first build.

Run these commands from the app root to test the native app and package it for the current machine.

```shell
roc test main.roc
sh signals.sh package
APP_ENV=testing SIGNALS_BUILT=true roc main.roc test
```

Extract `signals.tar.gz` into the deployment directory. It includes the executable, public files and license notices. Set the production URL and a stable application key in the process environment. Set `DB_CONNECTION=sqlite` and `SESSION_DRIVER=cookie` for this example. Run `./app serve` from that directory.

In a repository checkout, install jsdom 26 and Playwright in `tests/signals` for the optional integration tests. Install Chromium through Playwright. From the repository root, run `node tests/signals/wasm.mjs` after the frontend build. With the example running, run `node tests/signals/browser.mjs http://127.0.0.1:8195` to check drag, reload, session isolation and failed saves.
