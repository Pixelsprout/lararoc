# An input type states its rules and who may submit it

The notes app validates the same note form in `store!` and `update!`, and `update!` also authorizes the note. ADR 0020 puts the rule set at each call, so two handlers that share a form share a loose `rules` value. Laravel Rust and Laravel Go both put the rules on a type. An input type is a nominal record in `http/requests/`, such as `StoreNote := { title : Str, body : Nullable(Str) }`. Its method block has `parser_for : _`, a `rules = || { .. }` method that returns the rule set, and an `authorize! : Request => Try({}, Laravel.Error)` method. The handler annotates the record and calls `request.validate!()` with no argument. `validate!` finds both methods through the annotated type, runs `authorize!`, and then validates the input with the rules. The inline call of ADR 0020 becomes `request.validate_with!(rules)`. We chose the type because one file then holds the rules, field types, and authorization of a form. A Laravel form request does the same. We chose the name `validate!` because Laravel Go names its type-driven call `Validate`. We chose `validate_with!` over Go's `ValidateInto` because the name states the argument, the rule set. In Roc, the annotation already states the target.

## Considered options

- **An optional `authorize!`.** Laravel Go makes `Authorize(r)` optional. Rejected: Roc has no optional methods, and Laravel Rust also makes every input say who may submit it.
- **A `fills = Post` setting that fills the model from the input, as Laravel Rust does.** Rejected: the fillable columns are a record type (ADR 0012), so the handler copies the fields into `create!` and a missing or wrong field is still a compile error. Laravel Go also copies the fields by hand.
- **`validate_into!` for the inline call, as Laravel Go `ValidateInto`.** Rejected: `into` names the target, and Go needs it because the call takes a pointer to the struct. A Roc call has no target argument, so the name states nothing.
- **Keep the name `validate!` for the inline call, and add `validate_input!` for the type.** Rejected: the type is the taught form, so it gets the short name. The rename breaks the notes app and the guide, which is acceptable before the first release.
- **`rules : {} -> rules`.** Rejected: a model states its table as `table = || "notes"`, so the input type uses the same zero-argument form.

## Consequences

- The input type's `authorize!` runs before the rules. A deny gives 403 and not validation errors, as in Laravel and Laravel Go. A guest that `Auth.id!` refuses gives the unauthenticated response.
- Each of the three Laravel Rust settings is one body of the input type's `authorize!`: `Ok({})` for anyone, `Auth.id!().map_ok(|_| {})` for a logged-in user, and `request.model!` with `Auth.authorize!` for a policy.
- An input type that authorizes with a policy finds its model in its `authorize!`. The handler then calls `request.model!` again and gets the same row with no query (ADR 0027).
- The input type needs the `parser_for : _` line, as a model does. Without it, `validate!` fails to compile with a message that names `parser_for`.
- An input type's `authorize!` that calls an effect, such as `request.model!`, needs its annotation. Without it, the compiler infers a pure function and rejects the effect. The docs teach the annotation on every `authorize!`.
- A missing `rules` or `authorize!` method is a compile error at the `validate!` call.
- `Unique` still takes the table and the column as text. `Unique(Note.table(), "title")` takes the table from the model, but a wrong column compiles and fails at the first run.
