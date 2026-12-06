# A policy is pure functions that return Access, and a deny leaves as a framework failure

The notes app lets only the owner view, edit, or delete a note. A policy is a module under `policies/`, such as `NotePolicy`, with pure abilities `User, Note -> Auth.Access`. `Auth.Access` is the closed union `[Allow, Deny]`, an alias in the `Auth` module as `Laravel.Error` is in `Laravel`. The bootstrap file registers no policy, because `laravel-rust` has no registry. A handler calls `Auth.authorize!(NotePolicy.update, note)`, which returns `Try({}, Laravel.Error)`. The host decodes the logged-in user from the guard row with the ability's first argument type, as `Auth.user!` does, and runs the ability. On `Deny`, the host returns `laravel-rust` `Access::deny("This action is unauthorized.").authorize()` as `Framework(failure)`, so the framework renders the 403: the Inertia error page with `error.message`, a JSON `{message}`, or the HTML page. A guest gets 403 and the ability does not run, as `laravel-rust` and Laravel both do. We chose `Access` over `Bool` because a policy that returns `Bool` cannot move to a richer type later without a break: Roc 0.1.0 cannot add a method to `Bool`. We chose `Framework(failure)` because `Abort(U16)` carries no message and a new `Error` tag breaks every exhaustive match (ADR 0002).

## Considered options

- **`Bool` abilities.** The most common Laravel form, and the shape of the `Channel` authorize function. Rejected: a deny message or a 404 later needs a second effect or a break.
- **`Deny(Str)` in `Access`.** Rejected for now: each policy repeats the default message. A later `DenyWith(Str)` tag does not break a policy that produces only `Allow` or `Deny`.
- **A new `Error` tag such as `Forbidden(Str)`.** Rejected: a breaking change to the closed union for a response that the framework already renders.
- **A `policies` field in the bootstrap file and an ability string, as in Laravel `Gate::authorize('update', $note)`.** Rejected: the Rust port passes the ability function (principle 2), and Roc has no discovery to resolve a string.
- **The unauthenticated error for a guest.** Rejected: both frameworks answer 403, and a guest reaches `authorize!` only on a route without `Authenticate`.

## Consequences

- Another user's note gives 403, not 404. `DenyAsNotFound` and `DenyWith(Str)` can come later as new `Access` tags. An app that matches on `Access` then breaks; a policy does not.
- `authorize!` does not find the record. A missing record stays a 404 from the lookup, before `authorize!` runs.
- An ability takes the user and one model. Abilities with no model (`create`, `viewAny`) or more arguments, a nullable user, the `before` hook, `Auth.can!`, and gates do not exist yet.
- `authorize!` fails as `Framework(failure)` outside a request, as each auth effect does (ADR 0019).
