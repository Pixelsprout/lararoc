# Docs voice

Read this before you write or edit a page in `guide/`, or the README.

The guide speaks in one voice on every page: a developer explaining lararoc to a colleague. [TanStack Start's docs](https://tanstack.com/start/latest/docs/framework/react/overview) are the model. They are direct and plain, they give the reason for each claim, and they state limits bluntly.

Guide pages are prose, not Simplified Technical English. Keep STE for plans, runbooks and agent notes.

## Rules

Each rule comes from review feedback on `guide/why.md`.

**Connect the sentences.** Each sentence should follow from the one before it. Use connecting words: *so*, *but*, *because*, *since*, *instead*, *that means*. Mix short and long sentences, so three in a row never have the same beat.

> Before: Each Roc call runs on a thread of the tokio blocking pool. The pool has 512 threads by default. When all threads are busy, a request waits in a queue.
>
> After: Every Roc call runs on a thread from tokio's blocking pool, which has 512 threads by default. When they are all busy, requests wait in a queue.

**Open with the claim.** The first sentence of a page or section says the point itself, not what the page will cover.

> Before: This page gives four reasons to write a Laravel-style application in Roc.
>
> After: lararoc is about as fast as Laravel Rust, but you write your application in Roc.

**Use the plain verb.**

> Before: lararoc serves requests at about the rate of Laravel Rust.
>
> After: lararoc is about as fast as Laravel Rust.

**Name the actor and use a verb, not a chain of "of" phrases.**

> Before: the cost of the move of each request onto a Roc thread
>
> After: moving each request onto a Roc thread

A possessive can fix a short chain ("the application's clock"), but if a sentence needs several, rewrite it around the action.

> Before: Each installer creates applications for its own release, so to start an application on a newer release, install that release's installer.
>
> After: The installer always starts applications on the release you installed it from. To start one on a newer release, run `roc install` again with the URL from that release.

**Define a term before the sentence that needs it.** If a sentence leans on "the host", the reader already knows what the host is.

**Give each list item a payoff.** Say what the fact gets the reader.

> Before: A route list is a list of values.
>
> After: A route list is a list of values, so `roc check` can see every route and reject a duplicate name before the app runs.

**End a paragraph on its last fact.** Fold a short closing line into the sentence before it, or cut it.

> Before: A reader can see from a type which functions do I/O. A coding agent can see the same thing.

**Name the thing.** Write "code where effects and errors are in the types", not "code of this shape".

**Contrast at the point of contrast.** Put "Unlike Effect, Roc ..." where the difference is, not as a separate sentence at the end.

**Watch for "cost".** Say what actually happens: "takes 13% off throughput", "adds a thread hop", "takes 8.8 seconds".

### Proposed

These came up in the second batch (database, database testing, installation, testing) and are not reviewed yet.

**Write "once" and "twice",** not "one time" and "two times".

**Vary the links to other pages.** A paragraph that ends "The X documentation describes Y." on every page reads like a template. Lead with what the reader wants: "For how a model defines its factory, see the [factories documentation](factories.md)."

**Give the reason a step exists.** "You need both, because `DATABASE_URL` sets the default connection whatever its name" tells the reader why. Two flat facts side by side leave them to work it out.

**Don't restate what the page has already made clear.** Once the reader knows the application is Roc, a line saying they need neither PHP nor Rust adds nothing.

**Don't make the reader read ahead.** "If you know Laravel, you already know the names" only makes sense after the examples that follow it. State the fact first: "lararoc uses the same API as Laravel, so routes are `Route.get` ..."

**Don't list every step.** A run of three verbs ("downloads, checks, and builds") gives each step the same weight. Keep the steps the reader acts on or relies on, and say what each one gets them.

> Before: `roc install` downloads the bundle, checks it against the hash in the URL, and builds the installer once.
>
> After: `roc install` checks the download against the hash in the URL, then compiles the installer so later runs don't rebuild it.

**Say the plain thing, not a soft metaphor.** Write "only works with", not "belongs to". Write "the compiled installer", not "the result". A vague noun or a metaphor sounds careful but makes the reader translate it.

**Read it aloud.** If a phrase repeats a word ("install the installer") or trips you up when you say it, rewrite it.

**Join a fact to the step it sets up.** A fact followed by a bare order reads as two unrelated lines. Link them, so the reader sees why the fact matters.

> Before: If a step fails, `new` stops and lists the commands it did not finish. Fix the problem, then run those commands in the application directory.
>
> After: If a step fails, `new` stops and lists the commands it did not finish, so you can fix the problem and then run those commands yourself in the application directory.

**Say what makes the exception different.** Don't only announce "the one exception is X". Name the behaviour that differs.

> Before: The one exception is npm: if it is not installed, `new` skips `npm install`.
>
> After: npm is the exception: if it isn't installed, `new` skips `npm install` instead of stopping.

**Compare only where it matters.** Every comparison with Laravel, PHP or Laravel Rust asks the reader to hold two frameworks in mind. Make one when the difference changes what they do, such as a file that lives somewhere else. Otherwise describe lararoc on its own terms.

> Before: The application code starts at the root. There is no `app/` or `src/` directory, and no `Cargo.toml`.
>
> After: A full application has these entries at its root:

**Don't explain lararoc by analogy to PHP Laravel.** "As a Laravel controller does" asks the reader to know PHP Laravel and to work out how far the analogy holds. Laravel Rust and Laravel Go don't do this either: their docs say what a handler is without mentioning controllers. Describe the lararoc thing directly, and say what the reader does with it.

> Before: Put a group of handlers in one file in `http/handlers`, as a Laravel controller does.
>
> After: Put related handlers together in one file in `http/handlers`. Like a route file, it defines a type with the file's name.

Linking to the upstream docs is different. If Laravel's or Inertia's docs explain a concept that works the same way in every framework, such as Inertia's partial reloads or its page protocol, link to them instead of rewriting that explanation. Keep lararoc's own page to what differs: the names, the types, and the limits.

**Say what the reader can do, not what the software "knows".** "The platform knows a model only when a query names it" makes the reader work out what that means for them. Say the consequence.

> Before: The `Application` record has no field for models. The platform knows a model only when a query names it.
>
> After: `Application` has no field for models, because you don't register them. Each model states its own table, so any file that imports it can query it.

**Say when, in terms the reader acts on.** "At start" is our word, not theirs. Say "when you run a command, such as `serve` or `migrate`", so the reader knows what triggers it.

**Say where a limit comes from.** A bare number ("more than 256 commands") looks arbitrary, so the reader wonders whether it's a bug or something they can change. Give the reason, and say what it would take to raise it.

**Link a lararoc term the first time a page uses it.** Readers land on a section from search, not from the top of the guide. A word like "host" means something different in every stack, so link it to where the guide defines it.

**Put an aside in a note.** If a paragraph explains something the reader doesn't need to follow the page, such as why a limit exists, put it in a `> [!NOTE]` block so the main text keeps its flow.

**Make the reader the subject.** "The application states every route in its route files" makes the application the actor and stacks up "its". The reader writes the routes, so say "you".

> Before: The application states every route as data in its route files.
>
> After: You write every route as data in the route files.

**Lead with the choice the reader makes.** When two options differ, say when to pick each one, then what it gets them. Describing each option's mechanism side by side repeats its name and leaves the reader to work out which one they want.

> Before: A route in `web` runs the `web` middleware group, so it has a session, cookies, and the forgery check. A route in `api` runs the `api` middleware group and has no session.
>
> After: Put the pages and forms a browser uses in `web`, where each route gets a session, cookies, and the forgery check. Put the routes that other programs call in `api`, which has no session.

**If it's a list, show it as one.** Separate one-line paragraphs that each add a fact about the same thing read as disconnected, and the reader only realises halfway through that they form a list. Give them a lead-in and make them bullets.

**Tell it as a story about the visitor.** "Keeps the page that the guest asked for" names every part of the request in turn, like a spec. Say what happens to the person, in order, and call them "they".

> Before: When `Authenticate` sends a guest to the login page from a `GET` request, it keeps the page that the guest asked for. `Redirect.intended` sends the user to that page, else to the named route.
>
> After: If a guest opens a page that needs a login, `Authenticate` remembers the page and sends them to log in. After they log in, `Redirect.intended` sends them back to that page, or to the named route if there's no page to go back to.

**A function "accepts" its arguments.** "Takes" also means "takes time" or "takes from", so "`Redirect.route` takes a route name" can be misread. Keep "takes" for time ("takes 8.8 seconds").

> Before: `Redirect.route` takes a route name and a record of route parameters.
>
> After: `Redirect.route` accepts a route name and a record of route parameters.

**Write a condition as a clause, not a noun.** "A failed rule set leaves the handler" packs an event into a noun, and the reader has to unpack it. Say what happens.

> Before: A failed rule set leaves the handler through `?` as a `Framework(failure)`.
>
> After: If the input fails the rules, `validate!` fails with a `Framework` error, and the `?` stops the handler there.

**Say what the reader does, not what they shouldn't.** A "don't" makes the reader picture the mistake and then work out what to do instead. Tell them the thing that happens or the thing to write. Keep a "don't" only for a mistake that is easy to make and costs something, and give the reason with it.

> Before: You can't read that error, so don't match on it. The framework turns it into the right response for you.
>
> After: The framework then sends the response for it.

**Say "yet" for a feature that's missing for now.** Most missing Laravel features are gaps lararoc may fill later, and "not supported" reads as a decision against them. Write "aren't supported yet". Leave "yet" out only when the feature doesn't make sense in Roc, and then say why, so the reader doesn't wait for it.

> Before: Nested fields, custom messages, and the other Laravel rules are not supported.
>
> After: Nested fields, custom messages, and the other Laravel rules aren't supported yet.

**Say what an error message tells the reader.** "A message that names the field" is stock agent phrasing, and "names" is an odd verb for a message. Say what the reader learns from it.

> Before: These mistakes fail the request with a 500 and a message that names the field.
>
> After: These mistakes fail the request with a 500 instead, and the error message says which field has the mistake.

### Code examples

**Pipe a long chain into `Ok`.** When a handler returns a method chain that spans several lines, end it with `|> Ok` instead of wrapping it in `Ok(...)`. The chain then reads from top to bottom, and `Ok` comes last, once the value is built. Keep `Ok(...)` for a one-liner, such as `Ok(Inertia.render("About", {}))`. Don't pipe elsewhere: method calls already chain, because Roc resolves `value.method()` from the value's type.

> Before: `Ok(Redirect.route("notes.show", { note: note.id }).flash("toast", success("Note created.")))`
>
> After:
>
> ```roc
> Redirect.route("notes.show", { note: note.id })
> 	.flash("toast", success("Note created."))
> 	|> Ok
> ```

## Keep

Review left these alone, so don't rewrite them for style:

- Explaining a mechanism in plain words, such as "Roc counts the references to each value", even where a jargon term exists.
- A short list of three items where there really are three.
- A plain lead-in before a list of caveats, such as "Read the numbers with these limits:".
- Precise statements of what we measured and what we did not.
