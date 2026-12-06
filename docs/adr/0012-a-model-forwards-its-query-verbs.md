# A model forwards its query verbs

Laravel gives every model `find`, `create`, and the rest through a base class; `laravel-rust` does it in the `#[model]` macro. Roc has neither, so platform code cannot add a method to the app's `User`. The platform module `Model` holds the generic model verbs (`find!`, `find_or_fail!`, `first_where!`, `create!`), each of which finds the table from its result type. A model takes a verb with a forwarding entry of two lines in its method block, `find! : Model.Find(User)` and `find! = Model.find!`, and a handler then writes `user = User.find_or_fail!(id)?`. We chose this because the fidelity rules put the Laravel call form first, and the forwarding entry is the only form on Roc 0.1.0 that gives it with no annotation at the call.

## Considered options

- **Call the platform verb directly.** `user : User` on one line, then `user = Model.find!(1)?`. No lines in the model. Rejected as the taught form: every call needs a separate annotation line, and the call does not read as Laravel. It stays legal.
- **A query chain, `DB.table("users")` or `User.query()`.** Rejected for now: `example-app` needs three operations, and `where` is a reserved word in Roc, so the Laravel method name cannot exist. ADR 0016 later adds the chain `Note.query()`.
- **A flat error union for a read, `[NotFound, Framework(Failure)]`.** Rejected: `? |_| Abort(404)` then hides a database failure as a 404.
- **`NotFound` in the handler `Error`.** Rejected: a missing session key that passes through `?` would also become a 404.
- **A filter type that the model declares, or a probe function.** Both make the compiler reject a wrong column in a filter. Rejected: the first states every column a second time, and the second is obscure.

## Consequences

- A model file has two lines per verb that the app uses. The annotation line is required; without it the entry stays generic and the call fails to compile.
- A read returns `Try(Try(User, [NotFound]), Error)`. The first `?` passes a failure up and leaves the same shape as `Session.get!`. `find_or_fail!` returns `Try(User, Error)` and gives `Abort(404)` for no row.
- Every database failure is `Framework(failure)`: a unique violation, a lost connection, a missing column, a NULL in a field that is not `Nullable`. An app cannot tell them apart.
- The annotation of the `create!` entry states the fillable columns as a record type, `Model.Create(User, { name : Str, .. })`. A wrong or missing field in a create is a compile error. The columns of a create are stated a second time, in one place.
- A filter is a plain record, `User.first_where!({ email: email })`; several fields mean AND. A wrong column name compiles and fails at the first run.
- `{ email }` is a block in Roc, not a record, so `User.first_where!({ email })` passes a `Str`. It compiles, because a `Str` also has an encoder for the write format, and the platform reports it at the first run as `Framework(failure)`. The taught form is `{ email: email }`.
- The forwarding entry of `first_where!` leaves the filter type open: `first_where! : Model.FirstWhere(User, _)`.
- `create!` returns the full model. The host fills `created_at` and `updated_at`, because the framework fills them only for a Rust model. A write fires no model event.
- A hash is explicit: `password: Hash.make!("password")?`.
- The `DB` subsystem holds only `DB.transaction! : (() => Try(a, Error)) => Try(a, Error)`. An `Err` rolls back. The body takes no transaction argument.
- In a `where` clause, the `a.table : () -> Str` constraint must come last; Roc 0.1.0 reports a parse error for the other order.
