Home := [].{
	page : Str
	page =
		\\<!doctype html>
		\\<html lang="en">
		\\<head>
		\\<meta charset="utf-8">
		\\<meta name="viewport" content="width=device-width, initial-scale=1">
		\\<title>lararoc · Laravel-style web apps in Roc</title>
		\\<meta name="description" content="A Roc platform for writing Laravel-style web applications.">
		\\<link rel="icon" type="image/svg+xml" href="${docs}/assets/logo/lararoc-mark.svg">
		\\<link rel="preload" href="${docs}/assets/fonts/Geist-Variable.woff2" as="font" type="font/woff2" crossorigin>
		\\<link rel="stylesheet" href="${docs}/assets/style.css">
		\\<link rel="stylesheet" href="${docs}/assets/home.css">
		\\<script src="${docs}/assets/home.js" defer></script>
		\\</head>
		\\<body>
		\\<header class="site-head">
		\\<div class="wrap">
		\\<a class="brand" href="/"><img src="${docs}/assets/logo/lararoc-mark.svg" width="26" height="29" alt=""><span>lararoc</span></a>
		\\<nav aria-label="Site">
		\\<a href="${docs}/installation">Docs</a>
		\\<a href="${docs}/why">Why lararoc?</a>
		\\<a href="https://laravel.com/rust/docs">Laravel Rust ↗</a>
		\\<a href="https://github.com/Pixelsprout/lararoc/releases">Releases</a>
		\\<a href="https://github.com/Pixelsprout/lararoc">GitHub</a>
		\\</nav>
		\\</div>
		\\</header>
		\\<main class="home">
		\\<div class="wrap">
		\\${hero}
		\\${parts}
		\\${laravel_rust}
		\\${pure_functions}
		\\${agents}
		\\${benchmark}
		\\${install}
		\\</div>
		\\</main>
		\\${footer}
		\\${hexagon}
		\\</body>
		\\</html>
		\\
}

docs = "/docs"

hero : Str
hero =
	\\<section class="hero">
	\\<h1>Laravel-style web apps, written in Roc.</h1>
	\\<p class="lede">lararoc gives you routes, form requests, policies, migrations and feature tests in Roc, and the compiler checks every line before the app runs. Underneath, <a href="https://laravel.com/rust/docs">Laravel Rust</a> serves each request, and on Laravel's own benchmark lararoc kept pace with Laravel Rust 0.1.0: 1,991 requests per second to 1,990.</p>
	\\<div class="ctas">
	\\<a class="go" href="${docs}/installation">Read the docs →</a>
	\\<a href="${docs}/why">Why lararoc?</a>
	\\<a href="${docs}/why#framework-benchmark">The benchmark</a>
	\\</div>
	\\${flow}
	\\</section>

# home.js drives this figure.
flow : Str
flow =
	\\<figure class="flow" data-flow aria-label="A request for note 42 goes from the browser through Laravel Rust and the lararoc host into a Roc handler, and the page comes back">
	\\<div class="track">
	\\<div class="node"><span class="icon browser" data-anchor></span><b>Browser</b><small>a visitor opens a note</small></div>
	\\<div class="node lr"><svg data-anchor aria-hidden="true"><use href="#hex"/></svg><b>Laravel Rust</b><small>server, session, database</small></div>
	\\<div class="node host"><svg data-anchor aria-hidden="true"><use href="#hex"/></svg><b>lararoc host</b><small>passes requests to Roc</small></div>
	\\<div class="node app"><svg data-anchor aria-hidden="true"><use href="#hex"/></svg><b>Your handler</b><small>http/handlers/Notes.roc</small>
	\\<pre class="mini"><span data-l="1">note = request.model!("note")?</span>
	\\<span data-l="2">Auth.authorize!(NotePolicy.view, note)?</span>
	\\<span data-l="3">Ok(Inertia.render("Notes/Show", …))</span></pre>
	\\</div>
	\\<span class="packet" aria-hidden="true"></span>
	\\</div>
	\\<div class="groups"><span></span><span>Rust, shipped compiled with lararoc</span><span class="g-roc">Roc, the code you write</span></div>
	\\<figcaption class="say" aria-live="off"></figcaption>
	\\<button class="flow-pause" type="button" aria-pressed="false" hidden>Pause</button>
	\\</figure>

parts : Str
parts =
	\\<section class="ch">
	\\<div class="ghead">
	\\<h2><code>Route.get("/notes", Notes.index!)</code><span>lararoc keeps the structure of a Laravel app, with a pure functional API.</span></h2>
	\\<p>If you've built a Laravel app, you know where everything goes. These six files come from the notes app in the repository, where each person can see, edit and delete only their own notes.</p>
	\\</div>
	\\<div class="files">
	\\<div class="index" role="tablist" aria-label="Notes app files">
	\\<button role="tab" id="tab-routes" aria-controls="panel-routes" aria-selected="true" data-tab="routes"><b>Routes</b><small>routes/Web.roc</small></button>
	\\<button role="tab" id="tab-handler" aria-controls="panel-handler" aria-selected="false" tabindex="-1" data-tab="handler"><b>Handlers</b><small>http/handlers/Notes.roc</small><em>Laravel calls these controllers</em></button>
	\\<button role="tab" id="tab-request" aria-controls="panel-request" aria-selected="false" tabindex="-1" data-tab="request"><b>Form requests</b><small>http/requests/StoreNote.roc</small></button>
	\\<button role="tab" id="tab-policy" aria-controls="panel-policy" aria-selected="false" tabindex="-1" data-tab="policy"><b>Policies</b><small>policies/NotePolicy.roc</small></button>
	\\<button role="tab" id="tab-test" aria-controls="panel-test" aria-selected="false" tabindex="-1" data-tab="test"><b>Feature tests</b><small>tests/Ownership.roc</small></button>
	\\<button role="tab" id="tab-migration" aria-controls="panel-migration" aria-selected="false" tabindex="-1" data-tab="migration"><b>Migrations</b><small>database/migrations/…</small></button>
	\\</div>
	\\<div class="code">
	\\<div class="panel on" role="tabpanel" id="panel-routes" aria-labelledby="tab-routes" data-panel="routes">
	\\<pre><samp class="language-roc">routes : List(Route)
	\\routes = Route.group([Authenticate], [
	\\    Route.get("/notes", Notes.index!).name("notes.index"),
	\\    Route.post("/notes", Notes.store!).name("notes.store"),
	\\    Route.get("/notes/{note}", Notes.show!).name("notes.show"),
	\\    Route.put("/notes/{note}", Notes.update!).name("notes.update"),
	\\    Route.delete("/notes/{note}", Notes.destroy!).name("notes.destroy"),
	\\])</samp></pre></div>
	\\<div class="panel" role="tabpanel" id="panel-handler" aria-labelledby="tab-handler" data-panel="handler">
	\\<pre><samp class="language-roc">store! : Request => Try(Redirect, Laravel.Error)
	\\store! = |request| {
	\\    form : StoreNote
	\\    form = request.validate!()?
	\\    user_id = Auth.id!()?
	\\    note = Note.create!({ user_id: user_id, title: form.title, body: form.body })?
	\\    Redirect.route("notes.show", { note: note.id })
	\\        .flash("toast", success("Note created."))
	\\        |> Ok
	\\}</samp></pre></div>
	\\<div class="panel" role="tabpanel" id="panel-request" aria-labelledby="tab-request" data-panel="request">
	\\<pre><samp class="language-roc">StoreNote := { title : Str, body : Nullable(Str) }.{
	\\    parser_for : _
	\\
	\\    rules = || { title: [Required, String, Max(255), Rule.custom(not_shouting)], body: [Nullable, String] }
	\\
	\\    authorize! : Request => Try({}, Laravel.Error)
	\\    authorize! = |_request| Ok({})
	\\}
	\\
	\\not_shouting : Str -> Try({}, Str)
	\\not_shouting = |title|
	\\    if title == title.with_ascii_uppercased() and title != title.with_ascii_lowercased() {
	\\        Err("The :attribute must not be all capitals.")
	\\    } else {
	\\        Ok({})
	\\    }</samp></pre></div>
	\\<div class="panel" role="tabpanel" id="panel-policy" aria-labelledby="tab-policy" data-panel="policy">
	\\<pre><samp class="language-roc">## Only the owner of a note views, updates, or deletes it.
	\\NotePolicy := [].{
	\\    view : User, Note -> Auth.Access
	\\    view = owns
	\\
	\\    update : User, Note -> Auth.Access
	\\    update = owns
	\\
	\\    delete : User, Note -> Auth.Access
	\\    delete = owns
	\\}
	\\
	\\owns : User, Note -> Auth.Access
	\\owns = |user, note| if user.id == note.user_id Allow else Deny
	\\
	\\expect NotePolicy.view(user(1), note(1)) == Allow
	\\expect NotePolicy.delete(user(2), note(1)) == Deny</samp></pre></div>
	\\<div class="panel" role="tabpanel" id="panel-test" aria-labelledby="tab-test" data-panel="test">
	\\<pre><samp class="language-roc">Test.new("a user cannot update another user's note", |{}| {
	\\    intruder = User.factory().create!()?
	\\    note = Note.factory().create!()?
	\\    _ = Test.put("/notes/\${note.id.to_str()}")
	\\        .acting_as(intruder)
	\\        .form({ title: "Taken over" })
	\\        .send!()
	\\        .assert_status!(403)
	\\    Test.assert_database_has!("notes", { id: note.id, title: note.title })
	\\    Ok({})
	\\})</samp></pre></div>
	\\<div class="panel" role="tabpanel" id="panel-migration" aria-labelledby="tab-migration" data-panel="migration">
	\\<pre><samp class="language-roc">migration : Migration
	\\migration = Migration.new("2026_12_06_000000_create_notes_table", [
	\\    Schema.create("notes", [
	\\        Table.id(),
	\\        Table.foreign_id("user_id").constrained().cascade_on_delete(),
	\\        Table.string("title"),
	\\        Table.text("body").nullable(),
	\\        Table.timestamps(),
	\\    ]),
	\\])</samp></pre></div>
	\\</div>
	\\</div>
	\\<p class="more"><a href="https://github.com/Pixelsprout/lararoc/tree/main/examples/notes-app">Read the whole notes app on GitHub →</a></p>
	\\</section>

laravel_rust : Str
laravel_rust =
	\\<section class="lr-band">
	\\<h2><code>Laravel Rust 0.1.6</code><span>serves every request. You write the app on top of it, in Roc.</span></h2>
	\\<div>
	\\<p><a href="https://laravel.com/rust/docs">Laravel Rust</a> is Laravel's framework for Rust. lararoc has no web server of its own: its host is a small Rust program that hands your Roc code the HTTP server, database, session and commands that Laravel Rust already has. Each release pins one Laravel Rust version and ships the host compiled, so you never build Rust yourself.</p>
	\\<p class="links"><a href="https://laravel.com/rust/docs">Laravel Rust docs ↗</a><a href="${docs}/installation#meet-lararoc">Meet lararoc →</a></p>
	\\</div>
	\\</section>

pure_functions : Str
pure_functions =
	\\<section class="ch">
	\\<div class="ghead">
	\\<h2><span>Effects and errors are part of the type.</span></h2>
	\\<p>Most of a lararoc app is plain values and pure functions. The few functions that do I/O say so in their type, and <code>roc check</code> holds every line to it, so you can tell which lines reach the database, and so can a coding agent.</p>
	\\</div>
	\\<div class="sig">
	\\<p class="sig-line"><code>show! : <b>Request</b> <b>=&gt;</b> Try(<b>Inertia.Page</b>, <b>Laravel.Error</b>)</code></p>
	\\<dl class="sig-parts">
	\\<div><dt><code>Request</code></dt><dd>What it receives</dd></div>
	\\<div><dt><code>=&gt;</code></dt><dd>It does I/O</dd></div>
	\\<div><dt><code>Inertia.Page</code></dt><dd>What it returns</dd></div>
	\\<div><dt><code>Laravel.Error</code></dt><dd>What can fail</dd></div>
	\\</dl>
	\\</div>
	\\<div class="two">
	\\<div>
	\\<p class="file">http/handlers/Notes.roc</p>
	\\<pre><samp class="language-roc">show! : Request => Try(Inertia.Page, Laravel.Error)
	\\show! = |request| {
	\\    note : Note
	\\    note = request.model!("note")?
	\\    Auth.authorize!(NotePolicy.view, note)?
	\\    Ok(Inertia.render("Notes/Show", { note: note.to_prop() }))
	\\}</samp></pre>
	\\</div>
	\\<dl class="margin">
	\\<dt>line 4</dt><dd><code>request.model!</code> loads the note named by <code>{note}</code> in the URL. If there isn't one, the visitor gets a 404.</dd>
	\\<dt>line 5</dt><dd><code>Auth.authorize!</code> runs <code>NotePolicy.view</code>, a pure function with no I/O in its type, and answers a <code>Deny</code> with a 403.</dd>
	\\<dt><code>?</code></dt><dd>Each one stops the handler with a <code>Laravel.Error</code>, the only error type a handler returns.</dd>
	\\</dl>
	\\</div>
	\\</section>

# The roc check output is real: misspell `title` on line 31 of the notes app's Notes.roc to see it again.
agents : Str
agents =
	\\<section class="ch">
	\\<div class="ghead">
	\\<h2><code class="hint">Hint: Maybe titel should be title?</code><span>A coding agent reads this before it ever runs the app.</span></h2>
	\\<p>Misspell one field in the notes app and <code>roc check</code> tells an agent which line to fix and what to change it to. It needs no database and no <code>.env</code>, and it finishes in 0.16 seconds, so an agent can run it after every edit.</p>
	\\</div>
	\\<div class="focus">
	\\<p class="file">$ roc check main.roc</p>
	\\<pre class="out"><span class="err">── ✗ type mismatch ─────────────────────────────── http/handlers/Notes.roc:31:23</span>
	\\
	\\The first argument being passed to this function has the wrong type.
	\\
	\\note = Note.create!({ user_id: user_id, titel: form.title, body: form.body })?
	\\                    ^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^
	\\
	\\This argument has the type:
	\\
	\\    { body: Nullable(Str), titel: Str, user_id: I64 }
	\\
	\\But the function needs the first argument to be:
	\\
	\\    Note.Fillable
	\\
	\\<span class="hint">Hint: Maybe titel should be title?</span></pre>
	\\</div>
	\\<p class="also">The same check also rejects</p>
	\\<div class="notes3">
	\\<div><h3>Duplicate route names</h3><p>Two routes with one name fail the check, even when one is a <code>web</code> route and the other an <code>api</code> route.</p></div>
	\\<div><h3><code>Authenticate</code> on <code>api</code> routes</h3><p><code>Authenticate</code> and <code>RedirectIfAuthenticated</code> read the session, which <code>api</code> routes don't have, so Laravel Rust and Laravel Go answer every request to such a route with a 500.</p></div>
	\\<div><h3>A <code>login</code> route without <code>GET</code></h3><p>The auth middleware redirects visitors to <code>login</code>, <code>dashboard</code> and <code>home</code>. If one of them doesn't accept <code>GET</code>, Laravel Rust and Laravel Go end the redirect in a 405.</p></div>
	\\</div>
	\\</section>

benchmark : Str
benchmark =
	\\<section class="ch">
	\\<div class="ghead">
	\\<h2><code>1,991 req/s</code><span>Laravel Rust 0.1.0 managed 1,990 on the same benchmark.</span></h2>
	\\<p>Roc counts the references to each value and frees it when the count reaches zero, so a request never waits for a garbage collector. Unlike Rust, there are no lifetimes and no borrow checker to satisfy.</p>
	\\</div>
	\\<div class="race" data-race role="img" aria-label="Requests per second on Laravel's chirps benchmark: lararoc 1,991, Laravel Rust 0.1.0 1,990, Laravel PHP on Octane 227">
	\\<div class="r lararoc"><span class="name">lararoc</span><span class="bar"><i style="--w:99.55%"></i></span><span class="num">1,991</span></div>
	\\<div class="r"><span class="name">Laravel Rust 0.1.0</span><span class="bar"><i style="--w:99.5%"></i></span><span class="num">1,990</span></div>
	\\<div class="r"><span class="name">Laravel PHP</span><span class="bar"><i style="--w:11.35%"></i></span><span class="num">227</span></div>
	\\</div>
	\\<p class="fine">Requests per second on <a href="https://github.com/laravel/laravel-framework-benchmarking-2026">Laravel's chirps benchmark</a>, ramping to 2,000 with 1 vCPU and 4 GiB each, on an Apple M5 Mac. lararoc and Laravel Rust 0.1.0 both held the full rate, and lararoc used more memory. Laravel PHP ran on Octane. <a href="${docs}/why#framework-benchmark">Full results with latency and memory →</a></p>
	\\</section>

install : Str
install =
	\\<section class="end">
	\\<svg class="end-mark" aria-hidden="true"><use href="#hex"/></svg>
	\\<a class="big" href="${docs}/installation">Start with the installation guide →</a>
	\\<p>After you install Roc and Node, three commands take you to a running app:</p>
	\\<pre class="cmds"><span>$</span> roc install lararoc https://github.com/…/installer-&lt;hash&gt;.tar.zst
	\\<span>$</span> roc run lararoc new my-app
	\\<span>$</span> cd my-app &amp;&amp; npm run dev</pre>
	\\</section>

footer : Str
footer =
	\\<footer class="site-foot">
	\\<div class="wrap">
	\\<div>
	\\<a class="brand" href="/"><img src="${docs}/assets/logo/lararoc-mark.svg" width="22" height="25" alt=""><span>lararoc</span></a>
	\\<p>lararoc is not an official Laravel project. It is not affiliated with or endorsed by Laravel Holdings Inc. Licensed under UPL-1.0.</p>
	\\<p>lararoc is early software, so a new release can still break the API.</p>
	\\</div>
	\\<div><h4>Docs</h4><ul><li><a href="${docs}/installation">Installation</a></li><li><a href="${docs}/why">Why lararoc?</a></li><li><a href="${docs}/routing">Routing</a></li></ul></div>
	\\<div><h4>Project</h4><ul><li><a href="https://github.com/Pixelsprout/lararoc">GitHub</a></li><li><a href="https://github.com/Pixelsprout/lararoc/releases">Releases</a></li><li><a href="https://github.com/Pixelsprout/lararoc/issues">Issues</a></li></ul></div>
	\\<div><h4>Community</h4><ul><li><a href="https://www.roc-lang.org">Roc</a></li><li><a href="https://roc.zulipchat.com">Roc Zulip</a></li><li><a href="https://laravel.com/rust/docs">Laravel Rust docs</a></li><li><a href="https://github.com/laravel/rust-framework">Laravel Rust on GitHub</a></li></ul></div>
	\\</div>
	\\</footer>

# The lararoc logo as one hexagon, coloured by the --c1 to --c4 variables of the element that uses it.
hexagon : Str
hexagon =
	\\<svg width="0" height="0" style="position:absolute" aria-hidden="true">
	\\<symbol id="hex" viewBox="10 5 80 90">
	\\<polygon points="50,10 84.6,30 50,50" fill="var(--c1)"/><polygon points="50,10 50,50 15.4,30" fill="var(--c2)"/>
	\\<polygon points="15.4,30 50,50 50,90" fill="var(--c3)"/><polygon points="15.4,30 50,90 15.4,70" fill="var(--c4)"/>
	\\<polygon points="50,50 84.6,30 50,90" fill="var(--c1)"/><polygon points="84.6,30 84.6,70 50,90" fill="var(--c3)"/>
	\\</symbol>
	\\</svg>

expect Home.page.contains("<h1>Laravel-style web apps, written in Roc.</h1>")

expect Home.page.contains("<a class=\"go\" href=\"/docs/installation\">")

expect Home.page.contains("<a href=\"/docs/why#framework-benchmark\">")

expect Home.page.contains("_ = Test.put(\"/notes/\${note.id.to_str()}\")")
