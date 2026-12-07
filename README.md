<h1 align="center">
  <picture>
    <source media="(prefers-color-scheme: dark)" srcset="docs/logo/laravel-roc-wordmark-dark.svg">
    <img src="docs/logo/laravel-roc-wordmark.svg" alt="laravel-roc" width="360">
  </picture>
</h1>

<p align="center">
  <a href="https://github.com/Pixelsprout/laravel-roc/releases/latest"><img src="https://img.shields.io/github/v/release/Pixelsprout/laravel-roc" alt="Latest release"></a>
  <a href="https://github.com/Pixelsprout/laravel-roc/actions/workflows/ci.yml"><img src="https://github.com/Pixelsprout/laravel-roc/actions/workflows/ci.yml/badge.svg" alt="CI"></a>
  <a href="https://pixelsprout.github.io/laravel-roc/"><img src="https://img.shields.io/badge/docs-github.io-blue" alt="Docs"></a>
  <a href="LICENSE"><img src="https://img.shields.io/badge/licence-UPL--1.0-blue" alt="Licence: UPL-1.0"></a>
</p>

## What is laravel-roc?

laravel-roc is an experimental [Roc](https://www.roc-lang.org) platform for
writing Laravel-style web apps. You write routes, models, policies and tests
in Roc, and [Laravel Rust](https://github.com/laravel/rust-framework) runs the
HTTP server, the database, the session and the queue.

The platform is a Rust host, and your app is a Roc app. You write no Rust and
no PHP. The same app runs on macOS arm64, Linux x64 and Linux arm64.

## Warning

laravel-roc is in the early stages of development. Many Laravel features are
missing, and a new release can break the API. Each release pins one Roc
version and one Laravel Rust version. Roc itself can change from one version
to the next.

laravel-roc is not an official Laravel project. It is not affiliated with or
endorsed by Laravel Holdings Inc.

## Design goals

- **Laravel names, Roc types.** Routes, models, factories, policies and
  feature tests keep their Laravel names and shapes. A wrong field name in a
  create record fails `roc check`, before the app runs.
- **The app is data.** The app is one `Application` record. It lists the
  routes, the middleware, the migrations, the seeder and the tests.
- **One handler type.** A handler takes a `Request` and returns a page, a
  redirect or a response. The platform converts each framework failure to
  one type, `Laravel.Error`.
- **Only Roc to write an app.** Each release ships the host prebuilt, so an
  app author needs Roc and nothing else.
- **Easy to test.** A policy is a plain function, so `roc test` checks it
  with `expect`. Feature tests are app data, and `roc main.roc test` runs
  them against a fresh database.

## Docs

- [Installation](https://pixelsprout.github.io/laravel-roc/installation).
  Install Roc, then make and run a first app from a release. Start here.
- [Documentation](https://pixelsprout.github.io/laravel-roc/). One page per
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
- [GitHub Issues](https://github.com/Pixelsprout/laravel-roc/issues) is for
  bug reports and feature requests for laravel-roc.

### Contributing

To build the host from source, run the tests or learn how CI and releases
work, read [CONTRIBUTING.md](CONTRIBUTING.md).

## Getting started

Follow [Installation](https://pixelsprout.github.io/laravel-roc/installation)
to make an app with only Roc installed.

A handler is a Roc function. This one, from the notes app, validates a form,
creates a note for the logged-in user and redirects with a toast:

```roc
store! : Request => Try(Redirect, Laravel.Error)
store! = |request| {
	form : Form
	form = request.validate!({ title: [Required, String, Max(255)], body: [Nullable, String] })?
	user_id = Auth.id!()?
	note = Note.create!({ user_id: user_id, title: form.title, body: form.body })?
	Ok(Redirect.route("notes.show", { note: note.id }).flash("toast", success("Note created.")))
}
```

The full file is
[examples/notes-app/http/handlers/Notes.roc](examples/notes-app/http/handlers/Notes.roc).

## Licence

laravel-roc is licensed under the Universal Permissive License 1.0 (UPL-1.0).
See [LICENSE](LICENSE).
