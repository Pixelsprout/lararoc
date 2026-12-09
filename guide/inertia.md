# Inertia

- [Introduction](#introduction)
- [Configuration](#configuration)
    - [The Inertia Middleware](#the-inertia-middleware)
    - [The Root Template](#the-root-template)
    - [Vite](#vite)
- [Rendering Pages](#rendering-pages)
    - [Props](#props)
    - [Nullable Props](#nullable-props)
    - [Models as Props](#models-as-props)
    - [Status Codes and Headers](#status-codes-and-headers)
- [Shared Props](#shared-props)
- [Page Flash](#page-flash)
    - [Showing a Toast](#showing-a-toast)
- [Validation Errors](#validation-errors)
- [Error Pages](#error-pages)
- [The Starter Kit Components](#the-starter-kit-components)

<a name="introduction"></a>
## Introduction

[Inertia](https://inertiajs.com) renders the pages of a lararoc application with React. A handler returns a page: the name of a React component and a record of props. The browser gets the component with those props, and Inertia keeps the visit inside one page load.

The starter application is an Inertia and React application. The [notes app](https://github.com/Pixelsprout/lararoc/tree/main/examples/notes-app) is a larger example in the shape of Laravel Breeze. The Roc side and the React side meet at the props. The props record in Roc and the `Props` interface in TypeScript describe the same JSON object, and you keep the two in step by hand.

<a name="configuration"></a>
## Configuration

<a name="the-inertia-middleware"></a>
### The Inertia Middleware

`Inertia.middleware` makes the Inertia middleware. It accepts a `share!` function and the name of the error page component. By convention it lives in `http/middleware/HandleInertiaRequests.roc`:

```roc
HandleInertiaRequests := [].{
	middleware : Middleware
	middleware = Inertia.middleware({ share!, error_page: "Error" })

	share! : Request => Try({ auth : { user : Nullable({ id : I64, name : Str, email : Str }) } }, Laravel.Error)
	share! = |_request| {
		user : Try(User, [Guest])
		user = Auth.user!()?
		Ok({ auth: { user: Nullable.from_try(user.map_ok(User.to_prop)) } })
	}
}
```

Append the middleware to the `web` group in `main.roc`:

```roc
middleware: Application.Groups.{
	web: [Middleware.append(HandleInertiaRequests.middleware)],
},
```

The Inertia middleware must be in the `web` group. A handler that renders a page on a route without it fails with a 500.

<a name="the-root-template"></a>
### The Root Template

The first visit gets an HTML document. The framework renders it from `resources/views/app.html`. The template loads the Vite entry and the page component, then writes the Inertia head and the page:

```html
<head>
    {{ vite_react_refresh() }}
    {{ vite("resources/js/app.tsx", "resources/js/pages/" ~ page.component ~ ".tsx") }}
    {{ inertia_head }}
</head>
<body class="antialiased">
    {{ inertia }}
</body>
```

The client entry `resources/js/app.tsx` starts Inertia. The page component for the name `Notes/Show` is `resources/js/pages/Notes/Show.tsx`.

<a name="vite"></a>
### Vite

Vite builds the React side. `vite.config.ts` uses the Laravel Vite plugin with the entry `resources/js/app.tsx`, the Inertia plugin, React, and Tailwind CSS. During development, `npm run dev` runs the Vite development server next to the HTTP server:

```shell
npm run dev
```

To build the assets for production, run:

```shell
npm run build
```

<a name="rendering-pages"></a>
## Rendering Pages

`Inertia.render` accepts the component name and the props. A handler that renders a page returns `Inertia.Page`:

```roc
show! : Request => Try(Inertia.Page, Laravel.Error)
show! = |request| {
	note : Note
	note = request.model!("note")?
	Auth.authorize!(NotePolicy.view, note)?
	Ok(Inertia.render("Notes/Show", { note: note.to_prop() }))
}
```

For a page with no props, pass the empty record:

```roc
create! : Request => Try(Inertia.Page, Laravel.Error)
create! = |_request| Ok(Inertia.render("Auth/Login", {}))
```

<a name="props"></a>
### Props

The props must encode as a JSON object, so the props are a record. Each field becomes one prop. The page component reads the props with its own `Props` interface:

```tsx
export default function Show({ note }: { note: Note }) {
    return (
        <AppLayout title={note.title}>
            <Head title={note.title} />
            {/* ... */}
        </AppLayout>
    );
}
```

The props type must satisfy `Json.Encodable([])`. These rules follow:

- Use `Dec` or an integer type for a number. An `F32` or `F64` field is a compile error.
- An unsuffixed number literal is a `Dec` and encodes as `7.0`. Write `7.I64` for an integer.
- A nominal type is a prop only if it has an `encoder_for`.
- A tag, a tuple, and a `Dict` keep the builtin `Json` form. A tag does not encode as `null`, so use `Nullable` for a value that can be missing.
- `Timestamp` has no JSON encoder. Convert it to text first, such as with `to_rfc3339()`.

<a name="nullable-props"></a>
### Nullable Props

`Nullable(a)` is a value or `null`. It has the tags `Null` and `Value(a)`, and it encodes as `null` or the bare value. The page reads the prop as `string | null`, or the matching type:

```roc
to_prop : Note -> { id : I64, title : Str, body : Nullable(Str), updated_at : Str }
to_prop = |note| { id: note.id, title: note.title, body: note.body, updated_at: note.updated_at.to_rfc3339() }
```

```tsx
export interface Note {
    id: number;
    title: string;
    body: string | null;
    updated_at: string;
}
```

`Nullable.from_try` maps `Ok(x)` to `Value(x)` and any `Err` to `Null`. This turns a `Try` from a session read or `Auth.user!` into a prop.

A bare `Null` needs a type annotation when the compiler cannot infer `a`:

```roc
no_user : Nullable({ id : I64 })
no_user = Null
```

`Nullable` is also the column type of a nullable column. The [models documentation](models.md) describes columns.

<a name="models-as-props"></a>
### Models as Props

A model with no hidden column and no `Timestamp` column adds `encoder_for : _` and is a prop as it is. A model with a hidden column, such as `password`, has no `encoder_for`, so a page cannot receive it by mistake. Most models have `created_at` and `updated_at`, and a `Timestamp` does not encode to JSON. Give such a model a method that returns the fields the page needs:

```roc
## The user as a shared prop, without the hidden columns `password` and `remember_token`.
to_prop : User -> { id : I64, name : Str, email : Str }
to_prop = |user| { id: user.id, name: user.name, email: user.email }
```

A paginator maps its items with the same method:

```roc
Ok(Inertia.render("Notes/Index", { notes: notes.map(Note.to_prop) }))
```

<a name="status-codes-and-headers"></a>
### Status Codes and Headers

`Inertia.Page` has chain methods for the status code, a header, and a page flash:

```roc
Inertia.render("Notes/Show", { id: 7.I64 })
	.status(201)
	.header("X-Note", "7")
	|> Ok
```

<a name="shared-props"></a>
## Shared Props

The `share!` function of the Inertia middleware returns the shared props. The framework adds them to every page. In the notes app, every page gets `auth.user`, which is `null` for a guest.

`share!` is an effect, so it can read the session, the config, or the logged-in user. The example application shares the application name and a session value:

```roc
share! : Request => Try({ name : Str, status : Nullable(Str) }, Laravel.Error)
share! = |_request| {
	status : Try(Str, [NotFound])
	status = Session.get!("status")
	Ok({ name: Config.app!().name, status: Nullable.from_try(status) })
}
```

A page prop wins over a shared prop with the same key. On the React side, describe the shared props once and read them with `usePage`:

```tsx
export interface SharedProps {
    [key: string]: unknown;
    auth: { user: User | null };
}
```

```tsx
const { auth } = usePage<SharedProps>().props;
```

<a name="page-flash"></a>
## Page Flash

A page flash is one-time data for the next rendered page. It is outside the props, and the browser history does not keep it, so a reload does not show it again. Add a page flash with `.flash(key, value)` on a redirect or a page. The value is any JSON-encodable value:

```roc
Redirect.route("notes.show", { note: note.id })
	.flash("toast", success("Note created."))
	|> Ok
```

If you flash the same key twice, the last value wins. A page flash on a route without the Inertia middleware fails with a framework failure.

A page flash is not a session flash. `Session.flash!` writes to the session, and a page reads that value only if `share!` copies it into a prop. The [session documentation](session.md) describes the session.

<a name="showing-a-toast"></a>
### Showing a Toast

The notes app sends a toast after each write as the page flash key `toast`. The platform has no toast type, so you choose the shape. The notes app builds it with a helper:

```roc
success : Str -> { type : Str, message : Str }
success = |message| { type: "success", message }
```

On the React side, `AppLayout` mounts the kit `Toaster` from `components/ui/sonner.tsx`. Its `use-flash-toast` hook reads `flash.toast` as `{ type, message }` and shows the toast:

```tsx
return router.on('flash', (event) => {
    const flash = (event as CustomEvent).detail?.flash;
    const data = flash?.toast as FlashToast | undefined;

    if (!data) {
        return;
    }

    toast[data.type](data.message);
});
```

A feature test checks a page flash with the `flash` page check:

```roc
.assert_inertia!(|page| page.flash("toast", { type: "success", message: "Note created." }))
```

<a name="validation-errors"></a>
## Validation Errors

Inertia adds the `errors` prop to every page. When a request fails its rule set, the framework redirects back and the next page gets the first message of each field under `errors`, keyed by field name. A form built with `useForm` reads them:

```tsx
const form = useForm({ email: '', password: '' });

// ...

<Field
    label="Email"
    name="email"
    value={form.data.email}
    onValueChange={(value) => form.setData('email', value)}
    error={form.errors.email}
/>
```

You do not add `errors` to your shared props. The [validation documentation](validation.md) describes rule sets.

<a name="error-pages"></a>
## Error Pages

The `error_page` field of `Inertia.middleware` names the page component for an HTTP error, such as a 403 or a 404. An empty string means the framework error views. The field has no default, so you always write it.

The error page gets the prop `error: { status, message }`, and the shared props:

```tsx
interface Props {
    error: {
        status: number;
        message: string;
    };
}

export default function Error({ error }: Props) {
    return (
        <AppLayout title={`Error ${error.status}`}>
            <Head title={`Error ${error.status}`} />
            <Alert variant="destructive">
                <CircleAlert />
                <AlertTitle>{error.message}</AlertTitle>
            </Alert>
        </AppLayout>
    );
}
```

A denied policy renders this page with the message "This action is unauthorized.". The [authorization documentation](authorization.md) describes policies.

<a name="the-starter-kit-components"></a>
## The Starter Kit Components

The starter application has no component kit. The pages of the [notes app](https://github.com/Pixelsprout/lararoc/tree/main/examples/notes-app) use shadcn-style components built on `@ui-sdk/react`, in `resources/js/components/ui`. They include the button, card, dialog, input, sidebar, and the `Toaster`. `components.json` holds the shadcn configuration.

> [!NOTE]
> These components import `@ui-sdk/react`, not Radix. `npx shadcn add` installs a component from the default shadcn registry, which uses Radix, so check that a new component matches the others.
