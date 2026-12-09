# Pagination

- [Introduction](#introduction)
- [Paginating a Query Chain](#paginating-a-query-chain)
    - [The Current Page](#the-current-page)
- [The Paginator](#the-paginator)
    - [Reading the Items](#reading-the-items)
    - [Mapping the Items](#mapping-the-items)
- [The Paginator JSON](#the-paginator-json)
    - [Page Links](#page-links)
- [Rendering Page Links](#rendering-page-links)
- [Limitations](#limitations)

<a name="introduction"></a>
## Introduction

A paginator is one page of rows plus the counts and links that describe the other pages. `paginate!` ends a [query chain](queries.md) and returns a paginator. The [host](installation.md#meet-lararoc) builds the counts and links with the Laravel Rust `Paginator`, so the paginator JSON has the same keys as the JSON of Laravel's `paginate()`. The gap entry is the one difference, as the note under [Page Links](#page-links) shows.

<a name="paginating-a-query-chain"></a>
## Paginating a Query Chain

Call `paginate!` with the number of rows on each page. This is the index handler of the notes app:

```roc
index! : Request => Try(Inertia.Page, Laravel.Error)
index! = |_request| {
	user_id = Auth.id!()?
	notes = Note.query()
		.filter({ user_id: user_id })
		.latest()
		.paginate!(15)?
	Ok(Inertia.render("Notes/Index", { notes: notes.map(Note.to_prop) }))
}
```

The signature is:

```roc
paginate! : Query(a), U64 => Try(Paginator(a), Laravel.Error)
```

`paginate!` sends at most two queries. First it runs `count!` on the chain without its limit and offset. If the page starts before the total, it then fetches the rows of the page with a limit and an offset. If the page starts at or past the total, it fetches no rows.

<a name="the-current-page"></a>
### The Current Page

`paginate!` reads the page number from the `page` query parameter of the request, such as `/notes?page=2`.

- A missing, zero, or non-numeric `page` gives page 1.
- A `per_page` of 0 becomes 1.
- A page past the last page gives an empty `data`, `null` for `from` and `to`, and no redirect.

<a name="the-paginator"></a>
## The Paginator

`Paginator(a)` holds the items of the page and the values that describe the other pages. Its fields are not public, so you read it through two functions: `items` and `map`.

<a name="reading-the-items"></a>
### Reading the Items

`items` returns the rows of the page, as Laravel's `items()` does:

```roc
items : Paginator(a) -> List(a)
```

Because the query chain has no eager loading, a handler that needs a related model reads the page's foreign keys with `items` and loads the related rows with a second query. This handler from the [chirps benchmark app](https://github.com/Pixelsprout/lararoc/tree/main/bench/apps/lararoc-chirper) does what Laravel's `Chirp::with('author')` does:

```roc
page = Chirp.query().order_by_desc("id").paginate!(50)?
authors = authors_of!(page.items())?
Ok(Response.json(page.map(|chirp| with_author(chirp, authors))))
```

`authors_of!` collects the unique `author_id` values and runs `Author.query().filter_by("id", In(ids)).get!()`.

<a name="mapping-the-items"></a>
### Mapping the Items

`map` changes each item and keeps the other values:

```roc
map : Paginator(a), (a -> b) -> Paginator(b)
```

A model with a `Timestamp` or a hidden column has no JSON form, so a handler maps each row to a prop record before it renders the page. Give `map` the [to-prop method](models.md#models-as-props) of the model:

```roc
Ok(Inertia.render("Notes/Index", { notes: notes.map(Note.to_prop) }))
```

`Paginator(a)` has a JSON form when `a` has one. After `map`, the paginator is a prop.

<a name="the-paginator-json"></a>
## The Paginator JSON

The paginator encodes as the flat Laravel Rust paginator JSON:

| Key | Value |
| --- | --- |
| `current_page`, `last_page`, `per_page`, `total` | Numbers. `last_page` is at least 1. |
| `data` | The items of the page. |
| `from`, `to` | The 1-based positions of the first and the last item, or `null` on an empty page. |
| `path`, `first_page_url`, `last_page_url` | URLs from the request URL. |
| `prev_page_url`, `next_page_url` | A URL, or `null` on the first or the last page. |
| `links` | A list of `{ url, label, page, active }` entries. See [page links](#page-links). |

The page URLs drop the other query parameters of the request.

<a name="page-links"></a>
### Page Links

`links` holds the entries to render as page buttons, in this order:

1. The previous page, with the label `&laquo; Previous`. On page 1, its `url` and `page` are `null`.
2. One entry for each page in the window, with the page number as its label. The entry of the current page has `active: true`.
3. The next page, with the label `Next &raquo;`. On the last page, its `url` and `page` are `null`.

With more than 13 pages, the window shows the pages around the current page, plus the first two and the last two pages. A gap entry stands for the pages between:

```json
{ "url": null, "label": "...", "page": null, "active": false }
```

> [!NOTE]
> The Laravel Rust gap entry has no `page` key. The lararoc gap entry has `"page": null`.

<a name="rendering-page-links"></a>
## Rendering Page Links

The page component reads the paginator from its props. The notes app types the prop like this:

```ts
export interface Paginator<T> {
    data: T[];
    current_page: number;
    last_page: number;
    per_page: number;
    total: number;
    from: number | null;
    to: number | null;
    links: { url: string | null; label: string; page: number | null; active: boolean }[];
}
```

Render a link for each entry of `links` that has a `url`. The [Inertia documentation](inertia.md) describes pages and props.

<a name="limitations"></a>
## Limitations

Simple pagination, cursor pagination, a page parameter with another name, `with_query_string`, `appends`, a `Note.paginate!` model verb, and accessors other than `items`, such as `total`, aren't supported yet.
