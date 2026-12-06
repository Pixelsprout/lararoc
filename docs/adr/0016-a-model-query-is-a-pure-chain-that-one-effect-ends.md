# A model query is a pure chain that one effect ends

The notes app needs many rows, an order, a page, an update, and a delete, and `where` is a reserved word in Roc. A model gets one more forwarding entry, `query : Model.Query(Note)`, and `Note.query()` returns a `Query(Note)` value. Each chain step (`filter`, `filter_by`, `latest`, `oldest`, `order_by`, `order_by_desc`, `limit`, `offset`) is a pure function. Only the last verb (`get!`, `first!`, `count!`, `exists!`, `update!`, `delete!`, and later `paginate!`) is an effect. We chose this because the `laravel-rust` builder has the same split and also names its `where` method `filter`. A chain of data also fits ADR 0001 and can be tested without a database. This takes up the query chain that ADR 0012 rejected "for now".

## Considered options

- **More model verbs and no chain, such as `all_where!`.** Rejected: every combination of filter, order, and page needs one more verb.
- **A query with no model type, `DB.table("notes")`.** Rejected: a row has no table of its own, so the result has no type to parse into.
- **Operators as strings, `filter_op("votes", ">=", 50)`, and one method for each kind (`filter_in`, `filter_null`).** Rejected: the compiler cannot check the operator.
- **Operator tags inside the equality record, `filter({ votes: Ge(50) })`.** Rejected: one record then has two meanings, and the values encoder must accept tag unions.
- **A hidden `id desc` after `latest()`.** It makes rows with the same `created_at` come out in a fixed order. Rejected: Laravel does not do it. A test that needs the order moves the clock.
- **A model line `id = |note| note.id` so that the platform can read the row id.** This is the fallback, see Consequences.

## Consequences

- `filter` takes a record of equalities, as `first_where!` does. More than one field means AND, and each call adds its conditions with AND. A wrong column compiles and fails at the first run.
- `filter_by(column, op)` takes one operator tag. The tags copy the `laravel-rust` condition names: `Eq`, `Ne`, `Lt`, `Le`, `Gt`, `Ge`, `In`, `NotIn`, `Between`, `Like`, `IsNull`, `IsNotNull`.
- `latest()` and `oldest()` order by `created_at` only. Roc has no default arguments, so another column uses `order_by_desc` or `order_by`.
- `limit` and `offset` take `U64`. There is no `take` or `skip`.
- `first!` returns `Try(Try(a, [NotFound]), Error)`, the same shape as `first_where!`. `count!` returns `U64` and `exists!` returns `Bool`.
- A row has its own `update!` and `delete!`: `note.update!(form)` and `note.delete!()`. The annotation of the `update!` entry states the columns that an update accepts as a record type, as `Model.Create` does for a create. The row `update!` sets `updated_at` and returns the row as the database holds it. A row that is gone makes it fail as `Framework(failure)`. The row `delete!` does not fail for a row that is gone.
- The chain `update!` and `delete!` return the number of rows that they changed, as Laravel's mass update and delete do.
- The platform reads the row id from the open record type `{ id : I64, ..others }`, so the entry needs no extra line. This depends on a `:=` record unifying with a structural record. If a later Roc stops that, each model adds `id = |note| note.id` and the platform requires the method `a.id : a -> I64`. A model with no `id : I64` gets a long type error at the forwarding entry.
- The host fills `created_at` and `updated_at` from the framework clock, so a test can move the time.
- Or-groups, `group_by`, `having`, joins, and raw expressions are not part of the chain.
