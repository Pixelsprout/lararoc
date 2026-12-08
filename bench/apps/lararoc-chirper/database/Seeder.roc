import pf.Laravel
import pf.Timestamp
import ../models/Author
import ../models/Chirp

## The upstream seed migration: 10 authors and 200 chirps, all at 2026-01-01 00:00:00.
Seeder := [].{
	run! : {} => Try({}, Laravel.Error)
	run! = |{}| {
		at = Timestamp.from_parts(1767225600, 0)
		var $author = 1
		while $author <= 10 {
			_ = Author.create!({ id: $author, username: "author${$author.to_str()}", created_at: at, updated_at: at })?
			$author = $author + 1
		}
		var $chirp = 1
		while $chirp <= 200 {
			_ = Chirp.create!({ id: $chirp, text: "Chirp ${$chirp.to_str()}", author_id: ($chirp - 1) % 10 + 1, created_at: at, updated_at: at })?
			$chirp = $chirp + 1
		}
		Ok({})
	}
}
