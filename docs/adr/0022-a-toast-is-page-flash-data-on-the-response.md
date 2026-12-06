# A toast is page flash data on the response

The notes app shows "Note created." after a write. Two channels in `laravel-rust` can carry it. `Redirect::with` writes a session flash, and the app's Inertia share copies it into a prop, as in Laravel Breeze. `inertia::flash` fills the page `flash` field, which is not a prop and is not kept in the browser history. The shadcn `rust-react` kit's `use-flash-toast` hook reads only `page.flash.toast` as `{ type, message }`. So the notes app uses the page flash. The platform adds a pure `Response.flash(response, key, value)` that takes any JSON-encodable value. The host calls `laravel-rust` `inertia::flash` once for each key when it builds the response. A response can then carry a page flash on a redirect or on a render, as `.status` and `.header` carry their parts. If one key is set twice, the last value wins. The platform does not know the toast shape. The app builds `{ type: "success", message }` with its own helper.

## Considered options

- **Session flash and a shared `status` prop (`Redirect.with`).** The common Laravel Breeze pattern. Rejected: the kit's toast hook ignores it, so the app must write its own banner.
- **An effect `Inertia.flash!` before the redirect.** The Laravel `Inertia::flash()` facade form, with no change to `Response`. Rejected: a pure response keeps the flash with the redirect it belongs to, and a pure test can read it (ADR 0001).
- **A platform `Toast` type with `[Success, Info, Warning, Error]`.** Rejected: it ties the platform to one kit's hook.

## Consequences

- `Response` gets a list of page flash entries. This changes the host ABI.
- A response with a page flash on a route without the Inertia middleware fails as `Framework(failure)`, as `laravel-rust` does.
- `Session.flash!` stays the session tool. "Flash" and "Page flash" are two stores (see `GLOSSARY.md`).
- A session `Redirect.with` does not exist. An app that wants the `status` banner pattern calls `Session.flash!` and reads it in `share!`.
- The notes app drops `status` from its shared props. The tests assert the page `flash` field, not a session key.
