# Notes app

A notes app in Roc on this platform, with the shape of a Laravel Breeze app with Inertia and React. It is the acceptance bar of the "real CRUD app" milestone.

A user registers, logs in, and logs out. A logged-in user lists their notes, newest first, 15 per page, and creates, shows, edits, and deletes notes. A toast shows after each write. Only the owner of a note views, edits, or deletes it. Another user gets 403 and the `Error` page.

## Run the app

1. In the repository root, run `./build.sh`.
2. In this directory, run `cp .env.example .env`.
3. Run `roc main.roc key:generate`.
4. Run `roc main.roc migrate --seed`. The seeder adds the user `test@example.com` with the password `password`, and 30 notes for that user.
5. Run `npm install`.
6. Run `roc main.roc serve`.
7. In a second terminal, run `npm run dev:vite`.
8. Open `http://localhost:8000/register` in a browser.

## Run the tests

- Type check: `roc check main.roc`.
- Pure tests: `roc test main.roc`.
- Feature tests: `APP_ENV=testing roc main.roc test`.

`./test.sh` in the repository root runs all three.

## Files

| File | Content |
| --- | --- |
| `main.roc` | The bootstrap file. |
| `models/User.roc` | The user model, its guard provider, and its factory. |
| `models/Note.roc` | The note model, its query verbs, and its factories `factory` and `factory_for`. |
| `database/migrations/` | One `M<timestamp>_<name>.roc` file for each migration, and `Migrations.roc` with `all`. |
| `database/Seeder.roc` | The seeder. |
| `routes/Web.roc` | The guest routes, the authenticated routes with the seven note routes, and the fallback. |
| `http/handlers/` | `Register` and `AuthenticatedSession`, with the Breeze names, and the seven `Notes` handlers. `show`, `edit`, `update`, and `destroy` call `Auth.authorize!`. |
| `http/middleware/HandleInertiaRequests.roc` | The shared prop `auth.user`. |
| `policies/NotePolicy.roc` | The abilities `view`, `update`, and `delete`. Each one allows only the owner. |
| `tests/` | The feature tests. |

## Inertia pages

| Component | Props |
| --- | --- |
| `Auth/Register` | none |
| `Auth/Login` | none |
| `Notes/Index` | `notes`: the laravel-rust paginator JSON, each item `{ id, title, body, updated_at }` |
| `Notes/Create` | none |
| `Notes/Show` | `note: { id, title, body, updated_at }` |
| `Notes/Edit` | `note: { id, title, body, updated_at }` |
| `Error` | `error: { status, message }` |

Every page also gets `errors` (from Inertia) and `auth.user` (from the share). `auth.user` is `null` for a guest.

A note write sends the page flash `toast: { type, message }`. `AppLayout` mounts the kit `Toaster` (`components/ui/sonner.tsx`). Its `use-flash-toast` hook reads the flash and shows the toast. The page flash is not in the browser history, so a reload shows no toast.

The pages use the shadcn `rust-react` kit components in `resources/js/components/ui`. Do not edit those files by hand. Run `npx shadcn add` to update them.
