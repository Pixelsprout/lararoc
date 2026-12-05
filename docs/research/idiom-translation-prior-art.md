# Idiom translation prior art: Laravel for Rust and Laravel for Go

Research ticket: "Idiom translation prior art". Date: 2026-12-04.

Question: how did `laravel/rust-framework` and `laravel/go-framework` (with the app skeleton `laravel/go`) each reshape PHP Laravel idioms, what reasons do their documents give, and what did both ports keep?

## Sources and method

All claims about the ports come from primary sources read on disk.

| Short name | Source | Revision read |
| --- | --- | --- |
| `lrs/` | `laravel/rust-framework`, clone at `/private/tmp/claude-501/s/733879081706/scratchpad/refs/lrs` | branch `0.x`, commit `213c0c6e` |
| `rs-app/` | Rust app skeleton at `/Users/braedenfoster/playground/roc-laravel-experiment/example-app` | working copy |
| `lgo/` | `laravel/go-framework`, cloned with `gh` to `/private/tmp/claude-501/s/733879081706/scratchpad/refs/lgo-framework` | branch `0.x`, commit `c621424b` |
| `go-app/` | `laravel/go`, cloned with `gh` to `/private/tmp/claude-501/s/733879081706/scratchpad/refs/lgo-app` | commit `47666168` |

Labels used below:

- **Verified**: the cited file states it or shows it in code.
- **Stated reason**: the cited doc gives the reason in words.
- **Inference**: my reading. No doc states it.

Limits of this research:

- **The PHP forms are not verified in this session.** They come from general knowledge of Laravel 11/12 for PHP. No PHP source was read. Check them before anyone quotes them.
- **Neither port's docs compare themselves to PHP.** A case-insensitive search for `PHP`, `facade`, `Eloquent`, and `Artisan` across `lrs/docs/*.md`, `lrs/README.md`, `lrs/UPGRADE.md`, `lgo/docs/*.md`, `lgo/README.md`, and `lgo/UPGRADE.md` found no prose hits (one hit is the Twitter handle `@laravelphp` in `lgo/docs/head.md`). The only mention of PHP is an instruction to agents in each skeleton: "Never guess Laravel for Go APIs from Laravel PHP or other Go frameworks" (`go-app/AGENTS.md`; the same sentence for Rust is in `rs-app/AGENTS.md`). So every "reason for the change from PHP" below is either a reason the doc gives for the port's own design, or an inference.
- The docs were read by section, not end to end (each doc set is about 1.5 MB). Topics outside the ticket list (queues, mail, auth, broadcasting, workflows) were only sampled.
- Both UPGRADE.md files contain only a title. They give no history of design changes.

## Summary table

| Idiom | PHP (unverified) | Rust port | Go port |
| --- | --- | --- | --- |
| Facades | `Cache::get('k')` static proxy to a container binding | Free functions in modules, no context argument: `cache::get("k").await?`. A Tokio task-local holds the app | Package functions that take a context: `cache.Get[string](r, "k")`. No global state |
| Container / DI | `$app->singleton(...)`, constructor type hints, auto-wiring | Typed container kept: `app.singleton(...)`, `#[singleton]`, `Inject<T>` handler arguments | Container removed. One `Services` struct built once in `services.New`, read with `services.From(ctx)` |
| Models | `class Post extends Model`, dynamic attributes, active record | `#[model] struct Post`, generated `Post::query()`, typed column constants, `create!` / `update!` macros | Plain struct plus tags, generic functions `model.Query[Post]()`, `model.Create(ctx, &post)`, string column names |
| Relationships | Methods returning `hasMany(...)`, lazy loading by property access | Attribute fields `#[has_many] comments: HasMany<Comment>`; no lazy loading | Tagged fields ``Comments []Comment `model:"has_many"` ``; no lazy loading |
| Migrations | Anonymous class with `up()` and `down()` | One `pub async fn migrate(tx)` per file, found by a macro at compile time, forward-only | One function per file plus an entry in the `migrations.All` list, forward-only |
| Middleware | Class with `handle($request, Closure $next)` | `#[middleware] async fn(request, next)` with injected arguments | Type with `Handle(r, next)` method, or a plain function |
| Routing files | `routes/web.php`, `Route::get(...)` | `src/routes/web.rs`: `pub fn routes(route: &mut Router)` | `routes/web.go`: `func Web(route *routing.Router, cfg *config.Config)` |
| Config | `config/*.php` arrays, `config('app.name')`, `env()` | Typed sections; `src/config/*.rs` only where needed; `laravel::config().app.name` | Typed struct; no config files; `config.From(ctx).App.Name`; `Configure` function in bootstrap |
| Console | `class X extends Command`, `$signature` string | `#[command("name")] async fn` with clap-typed parameters; auto-discovered | Struct with `Name`, `Description`, `Flags`, `Run` methods; listed in `commands.All` |
| Events / listeners | Event class, listener class with `handle()`, auto-discovery | `#[derive(Event)]` struct, `#[listener] async fn`; auto-discovered | Plain struct, plain function, listed in `listeners.All` |
| Validation | `$request->validate([...])` string rules, or FormRequest class | Input struct with `#[validate(...)]` attributes, taken as `Valid<T>` argument | Input struct with a `Rules()` method returning rule values, called as `r.Validate[T]()` |
| Directory structure | `app/`, `bootstrap/`, `config/`, `database/`, `routes/`, ... | App code under `src/` (`src/app.rs`, `src/routes`, `src/http/handlers`, `src/models`, ...) | Go packages at repo root (`bootstrap/`, `routes/`, `handlers/`, `models/`, ...) |

Details and citations follow.

## 1. Facades

**PHP (unverified):**

```php
Cache::put('key', $value, 600);
Mail::to($user)->send(new Welcome());
$name = config('app.name');
```

**Rust (verified, `lrs/docs/context.md`, `lrs/docs/cache.md`, `lrs/docs/events.md`, `lrs/docs/configuration.md`):**

```rust
let name: Option<String> = cache::get("user:42:name").await?;
mail::to(&event.email).send(OrderReceipt { order_id }).await?;
let config = laravel::config();
```

**Go (verified, `lgo/docs/context.md`, `lgo/docs/cache.md`, `lgo/docs/events.md`, `lgo/docs/configuration.md`):**

```go
name, ok, err := cache.Get[string](r, "user:42:name")
err := mail.To(mail.Addr(e.Email)).Send(ctx, receipt)
name := config.From(r).App.Name
```

Verified facts:

- Neither port has a `Facade` type. Each framework subsystem is a module (Rust) or package (Go) of functions named after the PHP facade: `cache`, `mail`, `db`, `queue`, `config`.
- Rust keeps the call site free of a context argument. "Every request and console command your application handles runs in its own context, a Tokio task-local value that holds your application" (`lrs/docs/context.md`).
- Go passes the context on every call. "Laravel keeps none of the application's state in global variables. Instead, it puts the application in the context of each request, job, and command it runs" (`lgo/docs/lifecycle.md`). `*web.Request` implements `context.Context` (`lgo/docs/models.md`).
- A Go call with a context that does not carry the app panics with a message that names the correct context (`lgo/docs/context.md`).

Stated reasons:

- Both: avoid threading the application through every function. "Instead of passing the application down to every function that might need it..." appears in both `context.md` files.
- Go: no globals "is why each of your tests may build an application of its own ... and run in parallel with the others" (`lgo/docs/lifecycle.md`).
- Go: functions should take `context.Context` and not `*web.Request`, so the same function runs from a job, a command, or a test (`lgo/docs/context.md`).

Inference: both ports kept the facade *vocabulary* (subsystem name plus verb) and dropped the facade *mechanism* (static proxy over a container). Rust reproduces the PHP call shape with ambient task-local state. Go makes the hidden argument explicit.

## 2. Service container and dependency injection

**PHP (unverified):**

```php
$this->app->singleton(Stripe::class, fn ($app) => new Stripe(config('services.stripe.key')));

public function store(Request $request, Stripe $stripe) { ... }
```

**Rust (verified, `lrs/docs/container.md`):**

```rust
#[singleton]
async fn stripe(config: Section<StripeConfig>) -> laravel::Result<Stripe> {
    Ok(Stripe::new(&config.key))
}

pub async fn store(stripe: Inject<Stripe>) -> laravel::Result<Redirect> {
    stripe.charge(2_000).await?;
    Ok(Redirect::back())
}
```

Also available: `app.singleton(async |app| ...)`, `app.bind(...)`, `app.instance(...)`, trait contracts with `singleton_as` and `Inject<dyn Geocoder>`, and `laravel::resolve::<Stripe>().await?` outside handlers.

**Go (verified, `lgo/docs/services.md`, `go-app/services/services.go`, `go-app/bootstrap/app.go`):**

```go
type Services struct {
	Billing *billing.Client
}

func New(env *config.Env, app *laravel.App) Services {
	return Services{Billing: billing.NewClient(env.String("STRIPE_KEY", ""), "usd")}
}

func From(ctx context.Context) *Services {
	return laravel.ServicesOf[*Services](ctx)
}

// handler
services.From(r).Billing.Charge(r, 2000)
```

Verified facts:

- Rust keeps a container with singleton, bind, instance, contract binding, replacement, and lazy construction. It resolves by Rust type (`lrs/docs/container.md`).
- Go has no container. The app owns one struct. `Services: laravel.BuildServices(services.New)` registers the constructor (`go-app/bootstrap/app.go`). The Go doc set has no `container.md`; it has `services.md`.
- Both docs say: do not register stateless domain logic as a service. Write plain functions (`lrs/docs/container.md` "Reserve the container for types that hold configuration, external clients, shared state"; `lgo/docs/services.md` "Stateless domain logic does not need a struct or a field on `Services`").
- Both docs say: a singleton must not hold per-request state (`lrs/docs/container.md` "Singletons and shared state"; `lgo/docs/services.md` "Shared state and concurrency").
- Rust has per-request `bind` factories that read context values. Go puts per-request values on the context instead (`lgo/docs/services.md`).
- Service providers: Rust keeps a `ServiceProvider` trait for packages only; "Your application doesn't need a provider of its own, because `src/app.rs` has the same hooks" (`lrs/docs/lifecycle.md`). Go packages implement a `Register` method; the app uses `Options` fields (`lgo/docs/lifecycle.md`).

Stated reasons:

- Rust, against a single state struct: "Many Rust frameworks keep shared values in a single application state struct, such as Axum's `State` ... Laravel registers each service on its own instead. A handler asks for just the services it uses ... and a service that nothing asks for is never built" (`lrs/docs/container.md`).
- Go, for the single struct: "Passing dependencies explicitly keeps the graph visible in one place and lets the Go compiler catch missing arguments before your application ever runs" (`lgo/docs/services.md`).
- Go: services live on the application, not in package globals, so "every test builds its own isolated `Services` and can swap fields without affecting other tests running in parallel" (`lgo/docs/services.md`).
- Go: `services` is its own package because `bootstrap` imports handlers and jobs, and Go rejects import cycles (`lgo/docs/structure.md`).

Note: the two ports made opposite choices here, and each doc argues for its own choice. This is the largest divergence in the ticket's list.

## 3. Eloquent models

**PHP (unverified):**

```php
class Post extends Model { protected $fillable = ['title', 'body']; }

$posts = Post::where('votes', '>', 100)->whereNotNull('published_at')->latest('published_at')->get();
$post = Post::create(['title' => 'My first post', 'user_id' => $user->id]);
```

**Rust (verified, `lrs/docs/models.md`, `rs-app/src/models/user.rs`):**

```rust
#[model]
pub struct Post {
    pub id: i64,
    pub user_id: i64,
    pub title: String,
    pub body: Option<String>,
    #[default]
    pub votes: i64,
    pub published_at: Option<Timestamp>,
    pub created_at: Timestamp,
    pub updated_at: Timestamp,
}

let posts = Post::query()
    .filter(Post::votes.gt(100) & Post::published_at.is_not_null())
    .order_by(Post::published_at.desc())
    .get()
    .await?;

let post = create!(Post { title: "My first post", user: &user }).await?;
update!(post { published_at: laravel::now(), ..input }).await?;
```

**Go (verified, `lgo/docs/models.md`, `go-app/models/user.go`):**

```go
type Post struct {
	ID          int64      `json:"id"`
	UserID      int64      `json:"user_id"`
	Title       string     `json:"title"`
	Body        *string    `json:"body"`
	Votes       int64      `json:"votes" db:",default"`
	PublishedAt *time.Time `json:"published_at"`
	CreatedAt   time.Time  `json:"created_at"`
	UpdatedAt   time.Time  `json:"updated_at"`
}

posts, err := model.Query[models.Post]().
	WhereGt("votes", 100).
	WhereNotNull("published_at").
	Latest("published_at").
	Get(r)

post := models.Post{Title: "My first post", UserID: user.ID}
err := model.Create(r, &post)
err = model.Update(r, &post, db.Values{"title": form.Title})
```

Verified facts:

- Both ports model a row as a plain struct with one typed field per column. Neither has a base class or dynamic attributes.
- Rust: the `#[model]` macro generates associated functions (`query`, `find`, `create`, `update`, `delete`) and a typed column constant per field. The API keeps the PHP call shape `Post::query()` (`lrs/docs/models.md`).
- Go: "require no base struct or code generation". Operations are generic package functions that take the model type and a context (`lgo/docs/models.md`). Column names are strings.
- Both keep the Eloquent naming conventions: snake-case plural table name from the struct name, `id` key, `created_at` / `updated_at` maintained automatically, with overrides (`#[model(table = ...)]` in Rust, `TableName()` in Go).
- Mass assignment: PHP `$fillable` becomes a *fill struct* in Rust (`#[laravel::input(fills = Post)]`, spread with `..input`) and a hand-written struct literal in Go ("copy only the allowed fields into the model").
- Scopes: Rust scopes are associated functions that return a `db::Condition`. Go scopes are plain functions `func(*model.Builder[Post]) *model.Builder[Post]` applied with `.Scope(...)`.
- Route model binding: Rust takes the model as a handler argument (`pub async fn show(post: Post)`). Go calls `model.FromRoute[models.Post](r, "post")`.
- Hooks: both have `creating`, `updating`, `deleting`. Rust uses a `Hooks` trait and passes a `Draft<Self>` to `creating`, "because no model instance exists before an insert". Go uses pointer-receiver methods found by name.
- Model events: both dispatch `Created<M>`, `Updated<M>`, `Deleted<M>` after single-model writes, and both hold listeners until the transaction commits (Rust stated in `lrs/docs/models.md`; Go has the same events in `lgo/docs/models.md`).
- Nullable columns: `Option<T>` in Rust, `*T` in Go.

Stated reasons:

- Rust typed columns: "Because each column carries its Rust type, comparing `Post::votes` against a string fails at compile time rather than failing at runtime" (`lrs/docs/models.md`).
- Both, fill structs / form structs: a client can submit `is_admin=1`; the struct lists the only columns a request may write (`lrs/docs/models.md` "Fill structs"; `lgo/docs/models.md` "Taking values from a form").
- Go, context argument: "Every `model` function takes a `context.Context` carrying your application's database connection" (`lgo/docs/models.md`).

Inference: Rust spends macro power to keep the PHP surface (`Post::query()`, `create!`). Go accepts a different surface (`model.Query[Post]()`) to avoid code generation, and gives up compile-time column checks.

## 4. Relationships

**PHP (unverified):**

```php
public function comments(): HasMany { return $this->hasMany(Comment::class); }

$post = Post::with('user', 'comments')->findOrFail($id);
$post->comments; // lazy loads if not loaded
```

**Rust (verified, `lrs/docs/model-relationships.md`):**

```rust
#[belongs_to]
pub user: BelongsTo<User>,
#[has_many]
pub comments: HasMany<Comment>,

let post = Post::query().with((Post::user, Post::comments)).find_or_fail(id).await?;
```

**Go (verified, `lgo/docs/model-relationships.md`):**

```go
User     *User     `json:"user,omitzero" model:"belongs_to"`
Comments []Comment `json:"comments,omitzero" model:"has_many"`

post, err := model.Query[models.Post]().With("user", "comments").FromRoute(r, "post")
```

Verified facts:

- Both ports declare a relationship as a *field* on the struct, not a method.
- Both keep the Eloquent relationship names and set: has one, has many, belongs to, belongs to many, has one of many, has-through, polymorphic, many-to-many polymorphic, join-row (pivot) models. The two docs have near-identical section lists.
- Both keep `with` for eager loading, nested eager loading, constrained eager loads, and relationship counts.
- **Both remove lazy loading.**

Stated reasons:

- Rust: "Relationships are never lazy-loaded behind the scenes ... preventing accidental N+1 queries by design" (`lrs/docs/model-relationships.md`).
- Go: "Reading a relationship field never runs a query behind the scenes ... So you can always see where your code talks to the database, and a loop over posts can't quietly run a query for each post" (`lgo/docs/model-relationships.md`).

## 5. Migrations

**PHP (unverified):**

```php
return new class extends Migration {
    public function up(): void {
        Schema::create('posts', function (Blueprint $table) {
            $table->id();
            $table->foreignId('user_id')->constrained()->cascadeOnDelete();
            $table->string('title');
            $table->timestamps();
        });
    }
    public function down(): void { Schema::dropIfExists('posts'); }
};
```

**Rust (verified, `lrs/docs/migrations.md`, `rs-app/database/migrations/0001_01_01_000000_create_users_table.rs`, `rs-app/src/app.rs`):**

```rust
// database/migrations/2026_10_27_143000_create_posts_table.rs
pub async fn migrate(tx: &mut AnyTransaction<'_>) -> laravel::Result<()> {
    tx.schema()
        .create("posts", |table| {
            table.id();
            table.foreign_id("user_id").constrained().cascade_on_delete();
            table.string("title");
            table.timestamps();
        })
        .await
}

// src/app.rs
.with_migrations(laravel::db::migrations!("database/migrations"))
```

**Go (verified, `lgo/docs/migrations.md`, `go-app/database/migrations/`):**

```go
// database/migrations/2026_11_10_120000_create_posts_table.go
func createPostsTable(ctx context.Context) error {
	return schema.Create(ctx, "posts", func(table *schema.Blueprint) {
		table.ID()
		table.ForeignID("user_id").Constrained().CascadeOnDelete()
		table.String("title")
		table.Timestamps()
	})
}

// database/migrations/migrations.go
var All = []db.Migration{
	{Name: "2026_11_10_120000_create_posts_table", Run: createPostsTable},
}
```

Verified facts:

- Both keep: the `database/migrations/` directory, timestamp-prefixed file names, the default `0001_01_01_00000N_create_*_table` files, the `migrations` tracking table, the `Blueprint`-style schema builder with the same method names (`id`, `string`, `foreign_id().constrained().cascade_on_delete()`, `timestamps`, `remember_token`), and the commands `make:migration`, `migrate`, `migrate:fresh`, `schema:dump`.
- **Both are forward-only.** No `down` function and no rollback command.
- Both compile migrations into the binary.
- Both run each migration in a transaction by default. Rust opts out by parameter type (`&AnyConnection`). Go opts out with `NoTransaction: true` on the list entry.
- Discovery differs. Rust: the `migrations!("database/migrations")` macro reads the directory at compile time, and `build.rs` triggers a rebuild when the directory changes (`rs-app/build.rs`, `lrs/docs/structure.md`). Go: `make:migration` appends to the `All` list (`lgo/docs/migrations.md`).
- Framework tables: Rust uses a macro as the whole file (`laravel::cache::tables!();`). Go passes a helper as the `Run` value (`cache.CreateTables`).

Stated reasons:

- Forward-only, both: "Rolling back a schema change in production is often unsafe because dropping tables or columns risks losing live data" (`lrs/docs/migrations.md`, `lgo/docs/migrations.md`).
- Compiled in, both: "a deployed server runs them without your source files".

## 6. Middleware

**PHP (unverified):**

```php
class EnsureTokenIsValid {
    public function handle(Request $request, Closure $next): Response {
        if ($request->header('x-api-token') !== 'my-secret-token') { abort(403); }
        return $next($request);
    }
}
```

**Rust (verified, `lrs/docs/middleware.md`, `rs-app/src/http/middleware/mod.rs`):**

```rust
#[middleware]
pub async fn ensure_token_is_valid(request: Request, next: Next) -> laravel::Result<Response> {
    if request.header("x-api-token") != Some("my-secret-token") {
        laravel::abort!(403);
    }
    Ok(next.run(request).await)
}

route.get("/profile", profile::show).middleware(Authenticate);
```

**Go (verified, `lgo/docs/middleware.md`):**

```go
type Subscribed struct{}

func (Subscribed) Handle(r *web.Request, next web.Next) *web.Response {
	if !subscribed { return web.Redirect("/pricing") }
	return next(r)
}

route.Get("/preview", preview.Show).Middleware(web.MiddlewareFunc(noIndex))
```

Verified facts:

- Both keep the `(request, next) -> response` shape, the `web` and `api` middleware groups, global middleware with `append` / `prepend`, per-route `.middleware(...)`, and the default set (trim strings, convert empty strings to null, encrypt cookies, session, CSRF, trusted proxies and hosts).
- Rust middleware is a function. It may take injected arguments before `request` (`Auth<User>`, `Inject<T>`, `Section<T>`).
- Go middleware is a type with a `Handle` method; a plain function works through `web.MiddlewareFunc`. It reads everything from `r`.
- Location differs. Rust keeps `src/http/middleware/`. Go has no middleware package.

Stated reason (Go location): "A package of your own named `middleware` would share its name with Laravel's `middleware` package, so every file that used both would need an import alias" (`lgo/docs/structure.md`). Go puts each middleware in its feature package so a route "reads clearly: `billing.Subscribed{}`" (`lgo/docs/middleware.md`).

## 7. Routing files

**PHP (unverified):**

```php
// routes/web.php
Route::get('/users/{user}', [UserController::class, 'show'])->name('users.show');
Route::resource('photos', PhotoController::class);
```

**Rust (verified, `lrs/docs/routing.md`, `rs-app/src/routes/web.rs`, `rs-app/src/app.rs`):**

```rust
// src/routes/web.rs
pub fn routes(route: &mut Router) {
    route.get("/users/{user}", users::show);
    resource!(photos);
}

// links point at the handler function, not a name
let url = route!(users::show, 1)?;
```

**Go (verified, `lgo/docs/routing.md`, `go-app/routes/web.go`, `go-app/bootstrap/app.go`):**

```go
// routes/web.go
func Web(route *routing.Router, cfg *config.Config) {
	route.Get("/users/{user}", users.Show).Name("users.show")
	route.Resource("photos", routing.Resource{Index: photos.Index, Show: photos.Show})
}

link, err := urls.Route(r, "users.show", "user", 7)
```

Verified facts:

- Both keep three route files named `web`, `api`, `channels`; the `/api` prefix; the `web` group with session, cookies, and CSRF; the stateless `api` group; the `/up` health route; `{param}` URI syntax; route groups, prefixes, domain routing, fallback routes, form method spoofing; and the `route:list` command.
- Both keep resource routes with the seven actions `index`, `create`, `store`, `show`, `edit`, `update`, `destroy` and the same URIs.
- A route file is a function that receives a router. The bootstrap file names it. PHP's implicit file loading is gone in both.
- Controllers became *handlers*: one module (Rust) or package (Go) per resource, one function per action. Both `AGENTS.md` files tell authors to keep handlers resource-oriented with the standard CRUD actions.
- Named routes: Go keeps PHP dotted names (`users.show`). Rust removes names and links by handler path.
- Handler signature: Rust handlers take typed extractor arguments and return any response type or `laravel::Result<T>` (`lrs/docs/handlers.md`). Go handlers have one signature, `func(r *web.Request) *web.Response`, and return `web.Fail(err)` on error (`lgo/docs/handlers.md`).
- Resource registration: Rust `resource!(photos)` inspects the module's public function names. Go takes a struct of function fields.

Stated reason (Rust links): "Because your links point at handlers rather than URIs, you may change a route's URI without touching any code that links to it. If you rename or remove a handler, the compiler shows you every `route!` and `redirect!` call that still uses it" (`lrs/docs/routing.md`).

## 8. Config

**PHP (unverified):**

```php
// config/services.php
return ['stripe' => ['key' => env('STRIPE_KEY')]];

config('services.stripe.key');
```

**Rust (verified, `lrs/docs/configuration.md`, `rs-app/src/config/`):**

```rust
// src/config/services.rs
#[derive(Clone, Section)]
pub struct Stripe {
    #[env("STRIPE_KEY", required)]
    pub key: String,
}

// src/config/database.rs
#[config::section]
fn database(env: &Env) -> Database {
    let mut database = Database::from_env(env);
    database.add_connection("reporting", ConnectionConfig::new(/* ... */));
    database
}

laravel::config().app.name          // anywhere
config: Section<Stripe>             // handler argument
```

**Go (verified, `lgo/docs/configuration.md`, `lgo/docs/structure.md`):**

```go
// bootstrap/app.go
func configure(cfg *config.Config, env *config.Env) {
	cfg.Database.Connections = map[string]config.Connection{
		"reporting": {URL: env.String("REPORTING_DATABASE_URL", "")},
	}
}

config.From(r).App.Name
env.String("STRIPE_KEY", "")        // inside services.New
```

Verified facts:

- Both keep `.env`, `.env.example`, `.env.testing`, `APP_ENV`, `APP_DEBUG`, `APP_KEY`, `APP_URL`, and the PHP variable names (`DB_CONNECTION`, `CACHE_STORE`, `QUEUE_CONNECTION`, `SESSION_DRIVER`, `MAIL_MAILER`; see `go-app/tests/tests.go`).
- Both replace string-keyed arrays with typed structs. Both keep the framework section names (`app`, `session`, `mail`, `database`).
- Both read most settings from the environment and ship few or no config files. Rust ships three (`database.rs`, `cors.rs`, `services.rs`). Go ships none: "a new application has no configuration files" (`lgo/docs/structure.md`).
- Both validate the environment at startup and list every problem at once.
- App-specific settings: Rust uses a `Section` struct with `#[env]` attributes. Go has no section concept; settings are fields set in `services.New`.

Stated reason (both): typed fields. Rust: "a misspelled setting is a compile error instead of a silent mistake". Go: "a misspelled setting fails to compile instead of quietly reading an empty value" (both `configuration.md`).

## 9. Console commands

**PHP (unverified):**

```php
class PublishPost extends Command {
    protected $signature = 'posts:publish {id} {--force}';
    protected $description = 'Publish a draft post';
    public function handle(): int { ... }
}
```

**Rust (verified, `lrs/docs/console.md`, `rs-app/src/console/inspire.rs`):**

```rust
/// Publish a draft post.
#[command("posts:publish")]
pub async fn publish_post(
    /// The ID of the post to publish.
    id: i64,
    #[arg(long)]
    force: bool,
    console: &mut Console,
) -> laravel::Result<()> { /* ... */ }
```

**Go (verified, `lgo/docs/console.md`, `go-app/commands/`):**

```go
type PrunePosts struct{ days int }

func (*PrunePosts) Name() string        { return "posts:prune" }
func (*PrunePosts) Description() string { return "Delete stale drafts" }
func (p *PrunePosts) Flags(flags *flag.FlagSet) { flags.IntVar(&p.days, "days", 30, "...") }
func (p *PrunePosts) Run(ctx context.Context, c *console.Console) error { /* ... */ }

// commands/commands.go
var All = []laravel.Command{&PrunePosts{}}
```

Verified facts:

- Both keep `namespace:verb` command names and the Artisan built-in names: `migrate`, `migrate:fresh`, `db:seed`, `make:migration`, `route:list`, `key:generate`, `queue:work`, `schedule:work`, `schedule:list`, `cache:clear`, `schema:dump`, `list`, `help` (found by search across both doc sets).
- The CLI word changed from `php artisan` to `laravel`. The app binary is also the command runner: no arguments serves HTTP, a command name runs that command (`lrs/docs/console.md`, `lgo/docs/lifecycle.md`).
- Both keep the `inspire` example command and an hourly schedule entry for it (`rs-app/src/console/`, `go-app/commands/`).
- The schedule is a function that receives a `Schedule`: `schedule.command("inspire").hourly()` / `s.Command("inspire").Hourly()`.
- The PHP `$signature` string is gone in both. Rust derives arguments from typed function parameters through clap, and takes the description from the doc comment. Go uses the standard library `flag.FlagSet` plus an `Arguments()` method.
- Generators differ. The Go docs name `make:command`, `make:job`, `make:migration`, and `vendor:publish`. The Rust docs name only `make:migration`. (Verified by search; the Rust framework may have others that the docs do not name.)
- Directory name: `src/console/` in Rust, `commands/` in Go.

Inference: Go needs `make:command` and `make:job` because each generator must also edit an `All` list. Rust discovery makes that step unnecessary.

## 10. Events and listeners

**PHP (unverified):**

```php
class OrderPlaced { public function __construct(public Order $order) {} }
class SendReceipt { public function handle(OrderPlaced $event): void { ... } }

OrderPlaced::dispatch($order);
```

**Rust (verified, `lrs/docs/events.md`, `rs-app/src/events/mod.rs`, `rs-app/src/listeners/mod.rs`):**

```rust
#[derive(Event)]
pub struct OrderPlaced { pub order_id: i64, pub email: String }

#[listener]
pub async fn send_receipt(event: Event<OrderPlaced>) -> laravel::Result<()> { /* ... */ }

OrderPlaced { order_id, email }.dispatch().await?;
```

**Go (verified, `lgo/docs/events.md`, `go-app/events/example.go`, `go-app/listeners/`):**

```go
type OrderPlaced struct { OrderID int64; Email string }

func SendReceipt(ctx context.Context, e events.OrderPlaced) error { /* ... */ }

var All = []laravel.Listener{laravel.Listen(SendReceipt)}

err := event.Dispatch(ctx, events.OrderPlaced{OrderID: id, Email: email})
```

Verified facts:

- Both: an event is a plain data struct; a listener is a *function*, not a class with `handle`. The event type comes from the listener's parameter type.
- Both keep the `events/` and `listeners/` directories and ship `ExampleEvent` plus a listener for it.
- Rust discovers `#[listener]` functions automatically. Go requires an entry in `listeners.All`, and listeners run in list order.
- Go adds a feature with no direct PHP form: a listener whose parameter is an interface receives every event that implements it; `any` receives all events.
- Rust keeps the PHP call shape `Event.dispatch()`. Go uses `event.Dispatch(ctx, e)`.

Stated reasons:

- Go, plain data events: copy IDs and values into the event "rather than the `*web.Request`, so the listeners also work when a command or a test dispatches the event" (`lgo/docs/events.md`).
- Rust, owned values: "Events store owned values (like `String` rather than `&str`)" (`lrs/docs/events.md`).

Registration hazard (verified, both `structure.md` files): each discovery model has a silent failure. Rust: "If you forget a `mod` line, Rust skips the file without a warning, and nothing in it runs." Go: "If you forget to list a listener, though, Laravel never calls the listener, and nothing warns you."

## 11. Validation

**PHP (unverified):**

```php
$validated = $request->validate([
    'title' => 'required|max:255|unique:posts',
    'body'  => 'required',
]);
```

**Rust (verified, `lrs/docs/validation.md`):**

```rust
#[laravel::input(fills = Post)]
#[validate(anyone)]
pub struct StorePost {
    #[validate(required, max_length(255), unique(Post::title))]
    title: String,
    #[validate(required)]
    body: String,
}

pub async fn store(Valid(form): Valid<StorePost>) -> laravel::Result<Redirect> {
    let post = create!(Post { ..form }).await?;
    Ok(redirect!(show, post.id))
}
```

**Go (verified, `lgo/docs/validation.md`):**

```go
type StorePost struct {
	Title string `json:"title"`
	Body  string `json:"body"`
}

func (f *StorePost) Rules() validation.Rules {
	return validation.For(f,
		rule.Field(&f.Title, rule.Required, rule.Max(255), model.Unique[models.Post]()),
		rule.Field(&f.Body, rule.Required),
	)
}

form, err := r.Validate[StorePost]()
if err != nil { return web.Fail(err) }
```

Verified facts:

- Both replace the rules array with a typed input struct per form. Both keep the Laravel rule vocabulary (`required`, `max`, `unique`, `exists`, `date`, `sometimes`, password and file rules; the two docs have matching "Available rules" sections).
- Both keep the failure behaviour: a browser form gets a redirect back with errors and old input; an API client gets JSON errors.
- Both state that the field type replaces type rules ("you don't need rules for the type").
- Both keep the FormRequest idea of authorisation with the input. Rust enforces it: a type validated from a request "must say who may submit it" (`anyone`, `authenticated`, or an `authorize` function), or the handler "doesn't compile". Go has an "Authorizing the request" section but the quickstart needs no marker.
- "Sometimes": Rust has an enum `Sometimes::Missing | Sometimes::Present`. Go has a struct `validation.Sometimes[T]` with `Present bool` and `Value`.
- Rules are attributes in Rust and ordinary values in Go.

Stated reasons:

- Go, field pointers: "Because each field is referenced by its struct pointer (`&f.Title`), misspelled field names fail to compile" (`lgo/docs/validation.md`).
- Rust, `Valid<T>` as last argument: "because it reads the request's body" (`lrs/docs/validation.md`).

## 12. Directory structure

**PHP (unverified):** `app/Http/Controllers`, `app/Http/Middleware`, `app/Models`, `app/Console/Commands`, `app/Events`, `app/Listeners`, `app/Providers`, `bootstrap/app.php`, `config/`, `database/{migrations,seeders,factories}`, `public/`, `resources/{js,css,views}`, `routes/{web,api,console,channels}.php`, `storage/`, `tests/{Feature,Unit}`.

**Rust (verified, `lrs/docs/structure.md`, file listing of `rs-app/`):**

```text
Cargo.toml  build.rs  .env
src/main.rs  src/lib.rs  src/app.rs  src/testing.rs
src/routes/{web,api,channels}.rs
src/http/handlers/   src/http/middleware/
src/models/   src/config/   src/console/   src/events/   src/listeners/
database/{migrations,schema,seeders}/
resources/{js,css,views,images}/   public/   storage/   tests/
```

**Go (verified, `lgo/docs/structure.md`, file listing of `go-app/`):**

```text
go.mod  main.go  .env
bootstrap/app.go
routes/{web,api,channels}.go
handlers/<resource>/   models/   services/   commands/   events/   listeners/   jobs/
database/{migrations,schema,seeders,factories}/
resources/{js,css,views,images}/   public/   storage/   tests/feature/
```

Verified facts:

- Identical in both ports and in PHP: `database/migrations`, `database/seeders`, `resources/js/pages`, `resources/views`, `resources/css`, `public/`, `storage/app/{public,private}`, `storage/logs`, `tests/`, `.env`, `vite.config.ts`, `package.json`.
- PHP `app/` is `src/` in Rust and the repo root in Go. Go names the module `app`, and Rust requires the lib name `app`, so both import as `app::models::User` / `app/models`.
- One bootstrap file holds all wiring: `src/app.rs` (`Application::configure().with_*(...)` builder) and `bootstrap/app.go` (`laravel.Options{...}` struct literal). Tests start from the same function in both.
- Rust keeps PHP's `http/` nesting (`src/http/handlers`, `src/http/middleware`). Go flattens it (`handlers/`).
- Go's `routes/` is at the root as in PHP. Rust's is `src/routes/`.
- Factories: Rust keeps the factory in the model file (`rs-app/src/models/user.rs`; `rs-app/AGENTS.md` says "keep a model's factory and policy in the same file as the model"). Go keeps `database/factories/` as in PHP.
- Both docs recommend the same extra kind-directories (`jobs`, `mail`/`mails`, `notifications`, `policies`, `features`) and both also allow a feature module such as `billing`.

Stated reasons:

- Both: the fixed layout exists "so you, your teammates, and the agents that write code with you know where to find each part" (first paragraph of both `structure.md` files).
- Go: packages at the root, not under `internal/`, "because no other module imports your application"; name a package "for what it provides ... not for the kind of code it holds (like `util`)" (`lgo/docs/structure.md`).
- Go: "Laravel doesn't look through your directories, so it runs only the code that `bootstrap.Options` lists" (`lgo/docs/structure.md`).
- Rust: "Laravel finds your commands, schedule, listeners, jobs, services, feature flags, and config sections by their attributes in any declared module, so you don't register them in `src/app.rs`" (`lrs/docs/structure.md`).

## Conventions that BOTH ports kept unchanged

These are the candidates for "what makes an app feel like Laravel". All are verified in both ports unless marked.

Names and vocabulary:

1. The subsystem vocabulary: `cache`, `mail`, `queue`, `db`, `config`, `session`, `auth`, `schedule`, `event`, `validation`. A call reads `<subsystem>.<verb>` with no object to construct first.
2. The route file trio `web`, `api`, `channels`; the `web` and `api` middleware groups; the `/api` prefix; the `/up` health route.
3. Resource handlers with the seven action names `index`, `create`, `store`, `show`, `edit`, `update`, `destroy`, and the same URI table.
4. The router verb API: `route.get(uri, handler)`, `{param}` segments, `.middleware(...)`, groups, prefixes, fallback.
5. Command names with a colon namespace and the Artisan set: `migrate`, `migrate:fresh`, `db:seed`, `make:migration`, `route:list`, `key:generate`, `queue:work`, `schedule:work`.
6. The schema builder method names: `id`, `string`, `timestamp`, `nullable`, `unique`, `foreign_id().constrained().cascade_on_delete()`, `timestamps`, `remember_token`.
7. Relationship names: has one, has many, belongs to, belongs to many, has-through, polymorphic; `with` for eager loading.
8. Validation rule names and the "redirect back with errors and old input, or JSON for API clients" behaviour.
9. Model hook and event names: `creating`, `updating`, `deleting`; `Created`, `Updated`, `Deleted`.
10. Middleware named after what it does (`Authenticate`, `TrimStrings`, `PreventRequestForgery` in Rust) with the `(request, next)` signature.

Conventions over configuration:

11. Model-to-table naming: snake-case plural of the struct name; `id` key; automatic `created_at` / `updated_at`.
12. Environment-first config: `.env`, `.env.example`, `APP_*` variables, the PHP variable names, and working defaults so a new app has little or no config code.
13. Migration file naming with a timestamp prefix, and the `0001_01_01_00000N_create_{users,cache,jobs}_table` starters.
14. A `User` model, session auth, and an `inspire` command with an hourly schedule in every new app.

Layout and lifecycle:

15. The non-code directories: `database/{migrations,seeders}`, `resources/{js,css,views}`, `public/`, `storage/`, `tests/`.
16. Kind-based code directories: `routes`, `models`, `events`, `listeners`, `jobs`, handlers per resource.
17. One bootstrap file that lists routing, middleware, and auth, and one-line `main`. (This matches PHP 11+ `bootstrap/app.php`; unverified for PHP.)
18. One binary that serves HTTP with no arguments and runs a named command otherwise; the `laravel` CLI in development.
19. Batteries included: one framework supplies routing, ORM, migrations, validation, queues, cache, mail, sessions, scheduling, events, broadcasting, Inertia (`lgo/README.md`; matching doc file lists in both ports).
20. Testing through the real app: HTTP feature tests against the same bootstrap function, subsystem fakes, a refreshed database per test (`rs-app/AGENTS.md`, `go-app/AGENTS.md`).
21. The documentation itself: the same page set, the same section order, and the same worked examples (posts, Stripe, `OrderPlaced`, Mapbox geocoder) in both ports.

Changes that both ports made in the same direction (so these PHP idioms are evidently *not* required for the Laravel feel):

- No facade classes, no base classes, no dynamic properties.
- No lazy loading of relationships.
- No `down` migrations.
- Controllers became handler functions grouped by resource.
- String-keyed arrays (config, validation rules, mass-assignment attributes) became typed structs.
- Events are plain data; listeners are plain functions.
- The application does not write service providers.
- Stateless domain logic is plain functions, not service classes.

## Main divergences between the ports

| Topic | Rust | Go |
| --- | --- | --- |
| Ambient state | Task-local context; helpers take no context argument | Explicit `ctx` first argument on every framework call |
| Dependency injection | Typed container, `Inject<T>` | No container; one `Services` struct |
| Discovery | Attributes and macros find commands, listeners, jobs, services, config, migrations | Explicit `All` lists passed in `bootstrap.Options`; generators edit the lists |
| Handler signature | Variable typed extractor arguments; any response type; `?` for errors | Fixed `func(*web.Request) *web.Response`; `web.Fail(err)` |
| Model API | Generated `Post::query()`, typed columns, `create!` / `update!` | Generic `model.Query[Post]()`, string columns, `db.Values` maps |
| Route links | By handler path, compiler-checked | By dotted route name string |
| Validation rules | Attributes on fields | Values returned from a `Rules()` method |
| Config extension | `#[config::section]` files in `src/config/` | One `Configure` function; settings in `services.New` |
| Middleware home | `src/http/middleware/` | Feature packages |
| Bootstrap form | Builder with closures | Struct literal of options |

Inference: Rust uses macros to keep the PHP call shapes and to add compile-time checks. Go keeps call shapes only where plain language features allow it, and makes every dependency and registration visible in code.

## Observations for a pure functional language (Roc)

Everything in this section is **inference**. The claims about Roc come from general knowledge of the language (no macros, no reflection, no attributes, no mutable globals, effects supplied by the platform, records and tag unions with structural typing). They were not checked against Roc sources in this session. Check them against the Roc version the experiment uses.

Where the Go port's choices fit Roc better:

1. **Explicit registration lists.** Roc has no macros or attribute discovery. The Go pattern (`commands.All`, `listeners.All`, `migrations.All` as lists of `{ name, run }` values) is plain data and maps directly to a Roc list of records. The Rust discovery model has no Roc equivalent short of an external code generator.
2. **Bootstrap as one value.** `laravel.Options{...}` is a record literal. A Roc `main` that returns one record of routes, middleware, migrations, commands, and listeners is the same shape. The Rust builder with closures also works, but the record is the more natural Roc form.
3. **Fixed handler signature.** `Request -> Response` is an ordinary function type. The Rust extractor style needs type-directed argument resolution, which Roc does not have for arbitrary function arities.
4. **Services as one record.** A `Services` record built once from the environment is plain Roc. A container keyed by type needs runtime type identity or trait objects.
5. **Events and listeners as plain data and plain functions.** Both ports did this; Go did it with no derive or attribute.
6. **Validation rules as values.** `validation.For(f, rule.Field(...))` is a list of rule values. That is a combinator design and is idiomatic in a functional language. The Rust attribute form is not available.
7. **Migrations as a list of named functions.** No directory scan at compile time is needed.
8. **Domain logic as plain functions.** Both ports say this. It is the default in Roc.

Where the Rust port's choices fit Roc better:

1. **No context argument.** In Roc the platform host supplies effects. A call such as `Cache.get!("key")` can reach host-held application state with no `ctx` parameter. That is the Rust call shape (`cache::get("key").await?`), not the Go one. Go threads `ctx` because Go has no other per-request scope without globals; a Roc platform does not have that problem. The Go reason for avoiding globals (isolated parallel tests) still applies to the host design.
2. **Error handling.** Rust handlers return `laravel::Result<T>` and use `?`. Roc has `Result` and `?`. Go's `if err != nil { return web.Fail(err) }` has no reason to exist in Roc.
3. **Sum types.** Rust uses `Option<T>` for nullable columns and an enum for `Sometimes`. Roc tag unions express both directly. Go's pointers and `Present bool` structs are workarounds for a language without sum types.
4. **Typed, struct-literal writes.** `create!(Post { title, ..input })` is close to a Roc record literal or record update. Go's `db.Values{"title": ...}` string maps discard the typing that Roc records give for free.
5. **Compiler-checked links and columns.** The Rust goal (a rename breaks the build) suits Roc's type system. The Rust *mechanism* (macros that generate column constants) does not port. A Roc design would need another route, such as passing the handler function or a typed route value.

Open design questions these ports do not answer for Roc:

- **Models without macros or reflection.** Rust generates code per model; Go reflects over struct tags at run time. Roc has neither. The row-to-record mapping, the table name convention, and relationship declarations need a third mechanism (for example, decoding abilities plus an explicit model description value). This is the hardest idiom to carry over.
- **Mutation-shaped APIs.** The router (`route.get(...)` on `&mut Router`), the schema blueprint (`table.string(...)` inside a closure), and the schedule are all imperative builders in both ports. In Roc they must become lists of values or a pipeline. The method *names* can stay; the statement form cannot.
- **Hooks that mutate the model** (`Creating` in Go, `Draft` in Rust) must become functions that return a new value.

Suggested reading of the evidence: take the Go port's *structure* (explicit lists, one options record, plain functions, one handler type, rules as values) and the Rust port's *call-site ergonomics* (no context argument, `Result` with `?`, sum types, typed record writes). Keep the 21 shared conventions above as the fixed "Laravel feel" surface.
