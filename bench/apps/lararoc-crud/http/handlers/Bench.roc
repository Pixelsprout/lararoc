import pf.Laravel
import pf.Request
import pf.Response
import ../../models/Post

Bench := [].{
	posts! : Request => Try(Response, Laravel.Error)
	posts! = |_request| {
		posts = Post.query()
			.filter_by("deleted_at", IsNull)
			.order_by_desc("id")
			.limit(10)
			.get!()?
		Ok(Response.json(posts.map(|post| { id: post.id, title: post.title })))
	}
}
