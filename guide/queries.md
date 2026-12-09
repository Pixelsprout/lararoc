# Queries

- [Introduction](#introduction)
- [Starting a Query Chain](#starting-a-query-chain)
- [Running a Query Chain](#running-a-query-chain)
    - [Retrieving All Rows](#retrieving-all-rows)
    - [Retrieving the First Row](#retrieving-the-first-row)
    - [Counting Rows](#counting-rows)
- [Filters](#filters)
    - [Equality Filters](#equality-filters)
    - [Operator Filters](#operator-filters)
- [Ordering, Limit, and Offset](#ordering-limit-and-offset)
- [Chain Updates and Deletes](#chain-updates-and-deletes)
- [Testing a Query Chain](#testing-a-query-chain)
- [Limitations](#limitations)

<a name="introduction"></a>
## Introduction

A query chain describes which rows of one model to read or change. Each step of the chain is a pure function that returns a new chain, so nothing reaches the database until a verb ends the chain and runs it as one effect:

```roc
notes = Note.query().filter({ user_id: user_id }).latest().limit(15).get!()?
```

Each row comes back as the model, so this chain returns a `List(Note)` without an annotation.

<a name="starting-a-query-chain"></a>
## Starting a Query Chain

A model starts a query chain with a [forwarding entry](models.md#forwarding-entries):

```roc
query : Model.Query(Note)
query = Model.query
```

`Note.query()` returns a `Query(Note)` value on the `notes` table, with no condition, no order, and no limit. When a chain gets long, put one step on each line:

```roc
notes = Note.query()
	.filter({ user_id: user_id })
	.latest()
	.paginate!(15)?
```

<a name="running-a-query-chain"></a>
## Running a Query Chain

A verb ends the chain. Each verb is an effect, so its name ends in `!`:

| Verb | Result |
| --- | --- |
| `get!()` | `Try(List(Note), Laravel.Error)` |
| `first!()` | `Try(Try(Note, [NotFound]), Laravel.Error)` |
| `count!()` | `Try(U64, Laravel.Error)` |
| `exists!()` | `Try(Bool, Laravel.Error)` |
| `paginate!(per_page)` | `Try(Paginator(Note), Laravel.Error)`. See [pagination](pagination.md). |
| `update!(fields)` | `Try(U64, Laravel.Error)`. See [chain updates and deletes](#chain-updates-and-deletes). |
| `delete!()` | `Try(U64, Laravel.Error)`. See [chain updates and deletes](#chain-updates-and-deletes). |

<a name="retrieving-all-rows"></a>
### Retrieving All Rows

`get!` returns every row of the chain:

```roc
notes = Note.query().filter({ user_id: user_id }).order_by_desc("title").get!()?
titles = notes.map(|note| note.title)
```

<a name="retrieving-the-first-row"></a>
### Retrieving the First Row

`first!` returns the first row of the chain, with the same result type as `first_where!`, so the first `?` passes a failure up and leaves `Try(Note, [NotFound])`:

```roc
match Note.query().filter({ title: title }).first!()? {
	Ok(note) => Ok(note)
	Err(NotFound) => Err(Abort(404))
}
```

<a name="counting-rows"></a>
### Counting Rows

`count!` returns the number of rows, and `exists!` returns `Bool.True` if the chain has one row or more:

```roc
total = Note.query().filter({ user_id: user_id }).count!()?
has_drafts = Note.query().filter({ user_id: user_id, title: "Draft" }).exists!()?
```

On a chain with a limit or an offset, `count!` counts only the rows that the chain returns.

<a name="filters"></a>
## Filters

<a name="equality-filters"></a>
### Equality Filters

`filter` accepts a record, and each field adds one equality condition on the column of the same name. The conditions join with AND, and each `filter` step adds to the conditions of the earlier steps:

```roc
Note.query().filter({ user_id: user_id, title: "Draft" })
```

> [!WARNING]
> Write `{ user_id: user_id }`, not `{ user_id }`. In Roc, `{ user_id }` is a block, not a record. If the filter isn't a record, such as `filter("ann")`, the chain still compiles, but the verb returns `Framework(failure)` and sends no query.

<a name="operator-filters"></a>
### Operator Filters

`filter_by` accepts a column name and an operator tag, and adds one condition:

```roc
recent = Note.query().filter_by("id", Gt(100)).get!()?
drafts = Note.query().filter_by("title", In(["Draft", "Todo"])).get!()?
untitled = Note.query().filter_by("body", IsNull).count!()?
```

`filter_by` accepts these operator tags:

| Tag | Condition |
| --- | --- |
| `Eq(value)` | Equal to the value. |
| `Ne(value)` | Not equal to the value. |
| `Lt(value)`, `Le(value)` | Less than, or less than or equal to, the value. |
| `Gt(value)`, `Ge(value)` | Greater than, or greater than or equal to, the value. |
| `In(list)`, `NotIn(list)` | In the list, or not in the list. |
| `Between(low, high)` | Between the two values. |
| `Like(pattern)` | Matches a `Str` pattern, such as `"fir%"`. |
| `IsNull`, `IsNotNull` | The column is null, or is not null. |

A value is an `I64`, a `Str`, a `Bool`, a `Timestamp`, a `Nullable`, or a number literal. A whole number literal compares as an integer.

> [!WARNING]
> `filter_by` accepts any tag as the operator, because a closed tag union cannot type `IsNull` in Roc 0.1.0. So a wrong tag, such as `Gte(5)`, compiles, but the verb returns `Framework(failure)` and sends no query.

The column name is a `Str`, so a wrong column also compiles, and the verb fails with `Framework(failure)` when it runs.

<a name="ordering-limit-and-offset"></a>
## Ordering, Limit, and Offset

| Step | Adds |
| --- | --- |
| `latest()` | `order by created_at desc` |
| `oldest()` | `order by created_at asc` |
| `order_by(column)` | An ascending order on the column. |
| `order_by_desc(column)` | A descending order on the column. |
| `limit(n)` | At most `n` rows. `n` is a `U64`. |
| `offset(n)` | Skips `n` rows. `n` is a `U64`. |

Each order adds to the earlier orders:

```roc
notes = Note.query().order_by("title").order_by_desc("id").offset(1).limit(2).get!()?
```

> [!NOTE]
> `latest()` adds no `id` order, so rows with the same `created_at` come back in whatever order the database gives. To get a fixed order in a feature test, call `Test.travel!` between two creates, so the rows get different times.

<a name="chain-updates-and-deletes"></a>
## Chain Updates and Deletes

`update!` and `delete!` end a chain and change every row of it. Each returns the number of rows that it changed, as a `Try(U64, Laravel.Error)`:

```roc
updated = Note.query().filter({ user_id: user_id }).update!({ title: "Archived" })?
deleted = Note.query().filter_by("id", In([1, 2])).delete!()?
```

Chain writes follow these rules:

- `update!` accepts any record of fields and doesn't check it against the model type, so a wrong column fails only when the chain runs.
- A chain update sets `updated_at` to the framework clock, unless the fields set it or the model has no `updated_at` field.
- If the chain has an order, a limit, or an offset, the update or delete returns `Framework(failure)`, because the Laravel Rust builder refuses it.
- The writes run no model events.

To update or delete one model value, use the [row verbs](models.md#updating-models) `note.update!(fields)` and `note.delete!()`.

<a name="testing-a-query-chain"></a>
## Testing a Query Chain

A chain is data, so a pure `expect` can read it with no database:

```roc
expect Note.query().limit(15).chain.limit == Limit(15)

expect Note.query().latest().order_by("title").chain.orders == [
	{ column: "created_at", direction: Desc },
	{ column: "title", direction: Asc },
]
```

`roc test main.roc` runs these. For pure tests and feature tests in general, see the [testing documentation](testing.md).

<a name="limitations"></a>
## Limitations

Or-groups, `group_by`, `having`, joins, raw expressions, and eager loading aren't supported yet.
