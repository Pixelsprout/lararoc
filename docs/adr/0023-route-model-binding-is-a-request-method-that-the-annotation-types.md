# Route model binding is a request method that the annotation types

The notes app finds the note that `/notes/{note}` names in four handlers. `laravel-rust` gives two forms: the handler argument `Bound<T>` (or a bare `post: Post`), and `request.model::<T>("post")`. Both need a Rust `RouteModel` impl, and a Roc model is not a Rust type, so the host cannot use them. The platform adds `request.model!(name)` in pure Roc, with no host call. It reads the route parameter, parses it as an `I64` key, and calls `Model.find_or_fail!`. It takes its type from the result type, as `Auth.user!` does, so the taught form writes `note : Note` on the line before `note = request.model!("note")?`. The parameter name is always an argument. We chose the request method because it is the Rust port's name and argument (principle 2). It needs no line in the model.

## Considered options

- **A handler argument, as `Bound<T>`.** The Laravel and `laravel-rust` default. Rejected: a handler has one type, `Request => Try(Response, Laravel.Error)` (ADR 0002).
- **A forwarding verb, `Note.from_route!(request, "note")`.** It needs no annotation at the call, as ADR 0012 prefers. Rejected: Laravel and `laravel-rust` have no such model verb, and each model gets two more lines.
- **A default parameter name from the model, as `#[model]` does.** Rejected: Roc cannot read the name `Note` (ADR 0010). A `parameter = || "note"` entry in each model only moves the string.
- **A host binding through `laravel-rust` `find`.** Rejected: it needs a Rust type for each model. The pure Roc form is a few lines over `find_or_fail!`.
- **The app's own `find_note!` helper.** Rejected: every resource repeats it, and the prototype's version turned a missing parameter into a 404.

## Consequences

- A key that is not an `I64`, such as `/notes/abc`, gives `Abort(404)`. A key that finds no row gives `Abort(404)`. Both match `laravel-rust`.
- A route with no parameter of that name gives `Framework(failure)` that names the parameter, so a typo is a 500 and not a silent 404, as in `laravel-rust`.
- The key is the `id` column only (ADR 0010). `{post:slug}`, scoped child bindings, and a model that overrides how it is found do not exist.
- ADR 0027 replaces this consequence: a second `model!` call for the same parameter queries again. The request now keeps each bound row until a write to its table, so the second call runs no query.
- If the compiler can infer the type from a later line, such as `Auth.authorize!(NotePolicy.view, note)`, the annotation line can go. The docs still teach it.
