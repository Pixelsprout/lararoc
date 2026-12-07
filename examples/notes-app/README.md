# Notes app

A notes app in Roc on this platform, with the shape of a Laravel Breeze app with Inertia and React. It is the acceptance bar of the "real CRUD app" milestone.

This slice has register, log in, and log out. The notes pages are placeholders.

## Run the app

1. In the repository root, run `./build.sh`.
2. In this directory, run `cp .env.example .env`.
3. Run `roc main.roc key:generate`.
4. Run `roc main.roc migrate --seed`. The seeder adds the user `test@example.com` with the password `password`.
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
| `database/` | The migrations and the seeder. |
| `routes/Web.roc` | The guest routes, the authenticated routes, and the fallback. |
| `http/handlers/` | `Register` and `AuthenticatedSession`, with the Breeze names. |
| `http/middleware/HandleInertiaRequests.roc` | The shared prop `auth.user`. |
| `tests/` | The feature tests. |

## Inertia pages

| Component | Props |
| --- | --- |
| `Auth/Register` | none |
| `Auth/Login` | none |
| `Notes/Index` | none |
| `Notes/Create` | none |
| `Error` | `error: { status, message }` |

Every page also gets `errors` (from Inertia) and `auth.user` (from the share). `auth.user` is `null` for a guest.
