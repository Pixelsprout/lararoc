<h1 align="center">
  <picture>
    <source media="(prefers-color-scheme: dark)" srcset="docs/logo/lararoc-wordmark-dark.svg">
    <img src="docs/logo/lararoc-wordmark.svg" alt="lararoc" width="266">
  </picture>
</h1>

<p align="center">
  <a href="https://github.com/Pixelsprout/lararoc/releases/latest"><img src="https://img.shields.io/github/v/release/Pixelsprout/lararoc" alt="Latest release"></a>
  <a href="https://lararoc.com/docs"><img src="https://img.shields.io/badge/docs-lararoc.com-blue" alt="Docs"></a>
  <a href="LICENSE"><img src="https://img.shields.io/badge/licence-UPL--1.0-blue" alt="Licence: UPL-1.0"></a>
</p>

## What is lararoc?

lararoc is an experimental [Roc](https://www.roc-lang.org) platform for
writing Laravel-style web apps. You write routes, models, policies and tests
in Roc, and [Laravel Rust](https://github.com/laravel/rust-framework) runs the
HTTP server, the database and the session.

The platform is a Rust host, and your app is a Roc app. You write no Rust and
no PHP. The same app runs on macOS arm64, Linux x64 and Linux arm64.

## Warning

lararoc is in the early stages of development. Many Laravel features are
missing, and a new release can break the API. Each release pins one Roc
version and one Laravel Rust version. Roc itself can change from one version
to the next.

lararoc is not an official Laravel project. It is not affiliated with or
endorsed by Laravel Holdings Inc.

## Design goals

- **Laravel names, Roc types.** Routes, models, factories, policies and
  feature tests keep their Laravel names and shapes. A wrong field name in a
  create record fails `roc check`, before the app runs.
- **The app is data.** The app is one `Application` record. It lists the
  routes, the middleware, the migrations, the seeder and the tests.
- **One error type.** A handler accepts a `Request` and returns a page, a
  redirect or a response. The platform converts each framework failure to
  one type, `Laravel.Error`.
- **No Rust to write an app.** Each release ships the host prebuilt, so an
  app author needs Roc, and Node for the React pages of the starter app.
- **Easy to test.** A policy is a plain function, so `roc test` checks it
  with `expect`. Feature tests are app data, and `roc main.roc test` runs
  them against a fresh database.

## Docs

- [Installation](https://lararoc.com/docs/installation).
  Install Roc, then make and run a first app from a release. Start here.
- [Why lararoc?](https://lararoc.com/docs/why). The
  reasons to write a Laravel-style app in Roc, and what we measured.
- [Documentation](https://lararoc.com/docs). One page per
  topic, such as routing, models, validation, authorization and testing.
- [Examples](examples/). Runnable apps. In the
  [notes app](examples/notes-app/), a user registers, logs in, and creates,
  edits and deletes notes. A policy lets only the owner see a note.
- [Glossary](GLOSSARY.md) and [decision records](docs/adr/). The glossary
  defines the terms the platform uses. Each decision record says why one
  part of the API has its shape.

## Community

- [Roc Zulip](https://roc.zulipchat.com) is the Roc community's chat. Ask
  questions about Roc there.
- [GitHub Issues](https://github.com/Pixelsprout/lararoc/issues) is for
  bug reports and feature requests for lararoc.

### Contributing

To build the host from source, run `./build.sh`. Then run `./test.sh` to run
the test suites of the host, the platform, the docs site and the example apps.

To make the assets of a release, build the two Linux hosts as well, with
`./build-musl.sh arm64` and `./build-musl.sh x64`. Then run
`./release.sh <version>`, which writes the platform bundle and the installer
bundle to `dist/<version>`.

To build the docs site from the markdown in `guide/`, run `site/build.sh`.
The script writes the pages to `_site/docs`. A Node script colors their Roc
code, so the build needs Node 22 or later and a one-time `npm ci --prefix site`.

## Getting started

Follow [Installation](https://lararoc.com/docs/installation)
to install Roc and Node, then make a first app.

A handler is a Roc function. This one, from the notes app, validates a form
against the rules of its `StoreNote` input type, creates a note for the
logged-in user and redirects with a toast:

```roc
store! : Request => Try(Redirect, Laravel.Error)
store! = |request| {
	form : StoreNote
	form = request.validate!()?
	user_id = Auth.id!()?
	note = Note.create!({ user_id: user_id, title: form.title, body: form.body })?
	Redirect.route("notes.show", { note: note.id })
		.flash("toast", success("Note created."))
		|> Ok
}
```

The full file is
[examples/notes-app/http/handlers/Notes.roc](examples/notes-app/http/handlers/Notes.roc).

## Licence

lararoc is licensed under the Universal Permissive License 1.0 (UPL-1.0).
See [LICENSE](LICENSE).
