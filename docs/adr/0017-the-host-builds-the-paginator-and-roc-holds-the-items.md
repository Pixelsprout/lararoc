# The host builds the paginator and Roc holds the items

The notes app shows 15 notes per page, and the page prop must match the `laravel-rust` paginator JSON. `paginate!(per_page)` is the verb that ends a query chain (ADR 0016). It returns a `Paginator(a)`, which is a nominal type in the platform module `Paginator.roc`. `paginate!` is a platform Roc function. It reads the current page through a hosted effect, then runs `count!` on the chain. If the offset is less than the total, it fetches the page with `limit`, `offset`, and `get!`. Then a second hosted effect calls `laravel-rust` `Paginator::new` with the total, `per_page`, the current page, and the item count. That effect gives back every value except `data`. The host builds these values because the window and URL rules belong to `laravel-rust`, and the host wraps `laravel-rust` and does not reimplement it.

## Considered options

- **A Roc copy of the window, URL, `from`, and `to` rules.** Rejected: it reimplements `laravel-rust` and can drift from it.
- **One hosted effect that takes the chain and does the count, the fetch, and the page values.** Rejected: it copies the count-then-fetch logic into Rust, and the chain verbs already do both.
- **`Builder::paginate::<T>`.** Rejected: it needs a Rust row type (`FromRow`), and the host reads rows by a column list.
- **A custom encoder on a link type that leaves out the `page` key of a gap entry.** Rejected for now: it is more code for a key that the Inertia frontend does not read.

## Consequences

- The prop is the flat `laravel-rust` object: `current_page`, `data`, `first_page_url`, `from`, `last_page`, `last_page_url`, `links`, `next_page_url`, `path`, `per_page`, `prev_page_url`, `to`, `total`. It has no `meta` wrapper.
- One deviation: a gap entry in `links` gives `"page": null`. In `laravel-rust` the gap entry has no `page` key.
- `Paginator(a)` is opaque. Its only function is `map : Paginator(a), (a -> b) -> Paginator(b)`, which changes each item and keeps the other values. A model type has no JSON encoder, so a handler maps each row to a prop record before it renders.
- `paginate!` exists only on the chain. There is no `Note.paginate!` model verb yet.
- The page parameter is always `page`, and the page URLs drop the other query parameters. A missing, zero, or non-numeric `page` gives page 1. A `per_page` of 0 becomes 1. A page past the last page gives an empty `data`, `null` for `from` and `to`, and no redirect.
