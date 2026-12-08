import HostDb
import Nullable

## A page of items with the values of the `laravel-rust` paginator. `paginate!` on a query chain
## returns it. It encodes as the flat `laravel-rust` paginator JSON.
Paginator(a) :: {
	current_page : U64,
	data : List(a),
	first_page_url : Str,
	from : Nullable(U64),
	last_page : U64,
	last_page_url : Str,
	links : List(Link),
	next_page_url : Nullable(Str),
	path : Str,
	per_page : U64,
	prev_page_url : Nullable(Str),
	to : Nullable(U64),
	total : U64,
}.{
	## A gap entry gives `"page": null`. The `laravel-rust` gap entry has no `page` key.
	Link : { url : Nullable(Str), label : Str, page : Nullable(U64), active : Bool }

	encoder_for : _

	## The items of the page, as Laravel's `items()` gives them.
	items : Paginator(a) -> List(a)
	items = |paginator| paginator.data

	## Changes each item and keeps the other values.
	map : Paginator(a), (a -> b) -> Paginator(b)
	map = |paginator, change| Paginator.{
		current_page: paginator.current_page,
		data: paginator.data.map(change),
		first_page_url: paginator.first_page_url,
		from: paginator.from,
		last_page: paginator.last_page,
		last_page_url: paginator.last_page_url,
		links: paginator.links,
		next_page_url: paginator.next_page_url,
		path: paginator.path,
		per_page: paginator.per_page,
		prev_page_url: paginator.prev_page_url,
		to: paginator.to,
		total: paginator.total,
	}

	from_host : HostDb.Page, List(a) -> Paginator(a)
	from_host = |page, rows| Paginator.{
		current_page: page.current_page,
		data: rows,
		first_page_url: page.first_page_url,
		from: number(page.from),
		last_page: page.last_page,
		last_page_url: page.last_page_url,
		links: page.links.map(|link| { url: url(link.url), label: link.label, page: number(link.page), active: link.active }),
		next_page_url: url(page.next_page_url),
		path: page.path,
		per_page: page.per_page,
		prev_page_url: url(page.prev_page_url),
		to: number(page.to),
		total: page.total,
	}

	number : U64 -> Nullable(U64)
	number = |value| if value == 0 Null else Value(value)

	url : Str -> Nullable(Str)
	url = |text| if text == "" Null else Value(text)
}
