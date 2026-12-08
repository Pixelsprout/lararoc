import pf.Laravel
import pf.Nullable
import pf.Request
import pf.Response
import ../../models/Author
import ../../models/Chirp

## lararoc has no eager loading, so each handler loads the authors with a second query, as
## Laravel's `with('author')` and `load('author')` do: `where id in (...)` with the unique keys.
Chirps := [].{
	index! : Request => Try(Response, Laravel.Error)
	index! = |_request| {
		page = Chirp.query().order_by_desc("id").paginate!(50)?
		authors = authors_of!(page.items())?
		Ok(Response.json(page.map(|chirp| with_author(chirp, authors))))
	}

	show! : Request => Try(Response, Laravel.Error)
	show! = |request| {
		chirp : Chirp
		chirp = request.model!("chirp")?
		authors = authors_of!([chirp])?
		Ok(Response.json(with_author(chirp, authors)))
	}

	authors_of! : List(Chirp) => Try(List(Author), Laravel.Error)
	authors_of! = |chirps| {
		var $ids : List(I64)
		var $ids = []
		for chirp in chirps {
			if !$ids.contains(chirp.author_id) {
				$ids = $ids.append(chirp.author_id)
			}
		}
		if $ids.is_empty() Ok([]) else Author.query().filter_by("id", In($ids)).get!()
	}

	with_author = |chirp, authors| {
		id: chirp.id,
		text: chirp.text,
		author_id: chirp.author_id,
		created_at: Author.time(chirp.created_at),
		updated_at: Author.time(chirp.updated_at),
		author: author_of(chirp, authors),
	}

	author_of = |chirp, authors| {
		found = match authors.keep_if(|author| author.id == chirp.author_id).first() {
			Ok(author) => Ok(Author.to_prop(author))
			Err(_) => Err(NotFound)
		}
		Nullable.from_try(found)
	}
}
