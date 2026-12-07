app [application] { pf: platform "../../platform/main.roc" }

import pf.Application
import pf.Inertia
import pf.Middleware as PfMiddleware
import pf.Redirect
import pf.Route
import pf.Test

## Page checks that must fail. The command `test` must fail each test and print each failure.
application : Application
application = Application.{
	routing: Application.Routing.{
		web: [
			Route.get("/two", |_request| Ok(Inertia.render("Plain", { items: ["a", "b"], note: { title: "Groceries" } }))),
			Route.post("/toast", |_request| Ok(Redirect.route("toasted", {}).flash("toast", { type: "success", message: "Saved." }))),
			Route.get("/toasted", |_request| Ok(Inertia.render("Plain", {}))).name("toasted"),
		],
	},
	middleware: Application.Groups.{
		# The proofs share reads `Auth.user!`, and this app has no session guard.
		web: [PfMiddleware.append(Inertia.middleware({ share!: |_request| Ok({}), error_page: "Error" }))],
	},
	tests: [
		# `flash` on a key that is only a prop fails, so it does not read the props.
		Test.new("each failed page check records its own failure", |{}| {
			_ = Test.request("/two").header("X-Inertia", "true").send!()
				.assert_inertia!(|page| page.has_count("items", 3).equals("note.title", "Shopping").flash("note.title", "Groceries"))
				.assert_status!(201)
			Ok({})
		}),
		Test.new("the page flash is not a prop", |{}| {
			_ = Test.post("/toast").header("X-Inertia", "true").follow_redirects().send!()
				.assert_inertia!(|page| page.equals("toast", { type: "success", message: "Saved." }))
			Ok({})
		}),
	],
}
