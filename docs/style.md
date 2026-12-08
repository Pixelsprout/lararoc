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

**Use the possessive.** Write "the application's clock", not "the clock of the application". Write "once" and "twice", not "one time" and "two times".

**Vary the links to other pages.** A paragraph that ends "The X documentation describes Y." on every page reads like a template. Lead with what the reader wants: "For how a model defines its factory, see the [factories documentation](factories.md)."

**Give the reason a step exists.** "You need both, because `DATABASE_URL` sets the default connection whatever its name" tells the reader why. Two flat facts side by side leave them to work it out.

## Keep

Review left these alone, so don't rewrite them for style:

- Explaining a mechanism in plain words, such as "Roc counts the references to each value", even where a jargon term exists.
- A short list of three items where there really are three.
- A plain lead-in before a list of caveats, such as "Read the numbers with these limits:".
- Precise statements of what we measured and what we did not.
