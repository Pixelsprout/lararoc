# The request keeps each bound model until a write to its table

ADR 0023 finds a bound model in pure Roc, so a second `request.model!` call for the same parameter queries again. Input types (ADR 0025) make that second call the taught form: the input type's `authorize!` finds the note, and the handler finds it again. `laravel-rust` finds each record once per request, because `request.model`, `Bound`, and a form type's `authorize` share one `laravel::once_for` entry. The platform now does the same in the host. `Request.model!` calls the hosted effect `HostRequest.model!` with the parameter name, the table, the id, and the columns. The host keeps the row in a store that `laravel::once` gives each Laravel context. The key is the parameter name, the table, and the columns. After a write to a table, the host forgets the rows of that table. After a rollback or a failed commit, it forgets every row. We chose the host because `Request` is an immutable value, so Roc has no place to keep the row. We chose to forget a row on a write because `laravel-rust` keeps the first row for the whole request. A `model!` call after `note.update!` would then get the old row.

## Considered options

- **The `laravel-rust` store, through `find_at`.** Rejected: it needs a Rust `RouteModel` type for each model (ADR 0023), and `once_for` cannot remove an entry, so a write would leave a stale row.
- **A store in the host context of the dispatch function.** Rejected: a middleware and a handler are two dispatch functions, so they would not share a row. The Laravel context lasts for the whole request.
- **Keep rows only until the first write of the request.** Rejected: a write to another table, such as a log row, would make every binding query again. Forgetting by table needs no more code.
- **Key on the parameter name and the table only.** Rejected: two model types of one table can read different columns, so they would share a row of the wrong shape.

## Consequences

- A second `model!` call for the same parameter and model type runs no query, so the notes app's `update!` finds the note once.
- Each write of the host goes through `bound::write`, which forgets the rows of its table: the model verbs, a query chain's `update!` and `delete!`, and the guard's update of the remember token or the password. A new write effect must use it too.
- A key with no row is kept too, so a second call for it gives 404 with no query, as in `laravel-rust`.
- A feature test sends each request in its own Laravel context, so no row crosses from one request to the next.
- `Test.expects_database_query_count!` counts the queries of a test, as Laravel `expectsDatabaseQueryCount` does. The proofs app uses it to count the queries of two `model!` calls.
