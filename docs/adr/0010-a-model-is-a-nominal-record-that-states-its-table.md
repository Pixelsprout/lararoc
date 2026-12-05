# A model is a nominal record that states its table

Laravel derives the table of a model from the class name and hides columns with `$hidden`; `laravel-rust` does both in the `#[model]` macro and `#[serde(skip)]`. A Roc app instead writes a model as a nominal record in `models/User.roc`, with two fixed entries in its method block: `parser_for : _`, which asks the compiler for the function that reads a `User` from a row, and `table = || "users"`. A model with a hidden column carries no `encoder_for`, so it cannot be a prop; it has a method `to_props` that returns the visible plain record. We chose this because Roc has no macros and no reflection: platform code cannot read a module name, cannot add a derived method for the app, and cannot give one type two encoders.

## Considered options

- **A plain record alias.** It needs no `parser_for` line. Rejected: an alias cannot hold `table` or any method, and a type module needs a nominal type.
- **The table name from the module name.** The Laravel convention. Rejected: Roc cannot read the name `User`, so the app would state the name a second time in a different place.
- **A constant `table = "users"`.** Rejected by the compiler: a where clause can require only a function, so the entry is the zero-argument function `table : () -> Str`.
- **A hand-written `encoder_for` on the model that omits the hidden fields.** Four lines, and the model then goes to a page directly, as with `$hidden`. Rejected: one type has one `encoder_for`, and an app cannot name the `Json` format type, so the same encoder also omits `password` from an insert.
- **A field type that removes its own key from JSON.** Rejected by experiment: the derived record encoder always writes the key, and the result is invalid JSON.

## Consequences

- Every model file shows `parser_for : _`. The spec explains the three derive lines (`parser_for`, `encoder_for`, `is_eq`) one time.
- A platform function finds the table from the result type alone: `users : List(User)` is sufficient. A type with no `table` is a compile error that names the type.
- The primary key is the column `id`. A model cannot declare a different key.
- A handler writes `Inertia.render("Profile", { user: user.to_props() })`. The compile error for a `User` prop names `User` and `encoder_for`. `to_props` is a convention; the platform does not require the name.
- A model with no hidden column adds `encoder_for : _` and is a prop with no method.
- `PasswordHash` and `RememberToken` encode for the platform write format and not for `Json`. This is a second guard for an app that adds `encoder_for : _` to `User`; its error names only the missing method.
- The method block can take more entries (a factory, the auth side) with no change to the row type.
- The Application has no `models` field. The platform knows a model only when a query names it.
