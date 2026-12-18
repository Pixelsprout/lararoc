# Roc Signals

[Roc Signals](https://github.com/lukewilliamboswell/roc-signals) lets you write the page and its request handler in Roc. The page runs in the browser as WebAssembly. The starter uses plain CSS, so you can get started without Node or Tailwind.

## Create an application

Use Roc 0.1.0 and the [lararoc installer](installation.md) from release 0.3.0 or later.

The installer includes the browser runtime. On the first build, Roc downloads and caches the matching [Roc Signals platform](https://github.com/lukewilliamboswell/roc-signals/releases/tag/0.10.1) with its precompiled WebAssembly host. You can build the starter without Git or Zig.

```shell
roc run lararoc new my-app --kit=roc-signals
cd my-app
roc run lararoc dev
```

Open http://localhost:8000 and enter your name. The greeting changes as you type.

## Edit the welcome page

The app has two entry points. The root `main.roc` uses the lararoc platform to run the server. The browser entry point, `frontend/main.roc`, uses the Roc Signals platform to build the page.

Change the heading in `frontend/main.roc` or the styles in `frontend/signals.css`. The `dev` command runs `sh signals.sh watch` alongside the server. When you see “Built public/signals”, refresh the page.

The handler in `http/handlers/Welcome.roc` returns `RocSignals.render("welcome-v1")`. This sends the browser an HTML page that loads `frontend/bridge.mjs` from the build. The bridge starts the WebAssembly app.

## Add Tailwind CSS (optional)

If you want utility classes, install the [standalone Tailwind CSS 4 CLI](https://github.com/tailwindlabs/tailwindcss/releases) as `tailwindcss` on your path.

Add these lines at the top of `frontend/signals.css` so Tailwind looks for classes in the frontend directory.

```css
@import "tailwindcss" source(none);
@source "./";
```

In `signals.sh`, replace the line that copies `signals.css` with this command. Both the development watcher and the production build use it.

```shell
tailwindcss -i "$root/frontend/signals.css" -o "$out/signals.css" --minify
```

Try adding `text-blue-600` to the heading in `frontend/main.roc`.

```roc
Html.h1("Welcome to lararoc", "title text-blue-600"),
```

## Test and build

Run the tests from the app directory.

```shell
roc test main.roc
APP_ENV=testing roc main.roc test
```

Run `sh signals.sh package` to build for the current machine. The script puts the server executable and browser assets in `signals.tar.gz`.

## Share data with the server

The [Kanban example](https://github.com/Pixelsprout/lararoc/tree/main/examples/signals-app) shows how to share Roc types between the browser and a handler, save changes in the session and reject stale updates.
