# Each line uses syntax from the guide. The file need not compile.
## A doc comment.
store! : Request => Try(Redirect, Laravel.Error)
store! = |request| {
	form : StoreNote
	form = request.validate!()?
	user_id = Auth.id!()?
	note = Note.create!({ user_id: user_id, title: form.title, count: 1.5 })?
	Ok(Redirect.route("notes.show", { note: note.id }).flash("toast", "Saved ${note.id.to_str()}."))
}

Cors := [].{
	cors = |_env| Config.Cors.{ origins: ["*"] }
}

count_open = |notes| {
	var $total = 0
	for note in notes {
		if note.open and $total != 10 {
			$total = $total + 1
		} else {
			crash "unreachable"
		}
	}
	return $total
}

page = |query| query.get("page") ?? "1" |> Str.to_u64 == Ok(1)
title : Note -> Str
same = |a| a.ok!=b

label = |result|
	match result {
		Ok(note) => note.title
		Err(_) => "Missing"
	}

var $count = 0
for item in items {}
match item {}
if item {} else {}
return item
crash "unreachable"
