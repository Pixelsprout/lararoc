# Roc Signals

[Roc Signals](https://github.com/lukewilliamboswell/roc-signals) lets you write the page and its request handler in Roc. The page runs in the browser as WebAssembly. The starter uses plain CSS, so you can get started without Node or Tailwind.

## Create an application

Use Roc 0.1.0 and the [lararoc installer](installation.md) that lists `signals:build` in `roc run lararoc help`.

The installer includes the browser runtime. On the first build, Roc downloads and caches the matching [Roc Signals platform](https://github.com/lukewilliamboswell/roc-signals/releases/tag/0.10.1) with its precompiled WebAssembly host. You can build the starter without Git or Zig.

```shell
roc run lararoc new my-app --kit=roc-signals
cd my-app
roc run lararoc dev
```

Open http://localhost:8000 and enter your name. The greeting changes as you type.

## Edit the welcome page

The app has two entry points. The root `main.roc` uses the lararoc platform to run the server. The browser entry point, `frontend/main.roc`, uses the Roc Signals platform to build the page.

Change the heading in `frontend/main.roc` or the styles in `frontend/signals.css`. The `signals` line in [Procfile.dev](installation.md#dev-processes) runs `roc run lararoc signals:watch` alongside the server. If a build fails, the watcher keeps the previous assets and tries again when you edit a frontend file. When you see “Built public/signals”, refresh the page.

The handler in `http/handlers/Welcome.roc` returns `RocSignals.render("welcome-v1")`. This sends the browser an HTML page that loads `frontend/bridge.mjs` from the build. The bridge starts the WebAssembly app.

## Add Tailwind CSS (optional)

If you want utility classes, install the [standalone Tailwind CSS 4 CLI](https://github.com/tailwindlabs/tailwindcss/releases) as `tailwindcss` on your path.

Rename `frontend/signals.css` to `frontend/input.css`. Add these lines at the top so Tailwind looks for classes in the frontend directory.

```css
@import "tailwindcss" source(none);
@source "./";
```

Run Tailwind once before you start the server. Run it again before each production build so lararoc copies the latest styles.

```shell
tailwindcss -i frontend/input.css -o frontend/signals.css --minify
```

For development, add a second line to `Procfile.dev`. Tailwind writes `frontend/signals.css`, which triggers the Signals watcher.

```
css: tailwindcss -i frontend/input.css -o frontend/signals.css --watch=always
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

Run `roc run lararoc signals:build` to rebuild only the browser assets in `public/signals/`.

Run `roc run lararoc build` to build for the current machine. The CLI puts the server executable (`app`) and `public/signals/` in `signals.tar.gz`.

## Share data with the server

The [Kanban example](https://github.com/Pixelsprout/lararoc/tree/main/examples/signals-app) shows how to share Roc types between the browser and a handler, save changes in the session and reject stale updates.
