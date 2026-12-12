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

The starter application already uses Inertia and React, and the [notes app](https://github.com/Pixelsprout/lararoc/tree/main/examples/notes-app) is a larger example with registration, login, and notes that each user creates, edits, and deletes. The Roc side and the React side meet at the props: the props record in Roc and the `Props` interface in TypeScript describe the same JSON object, so you keep the two in step by hand.

<a name="configuration"></a>
## Configuration

<a name="the-inertia-middleware"></a>
### The Inertia Middleware

`Inertia.middleware` accepts a [`share!`](#shared-props) function and the name of the [error page](#error-pages) component, and returns the middleware. By convention it lives in `http/middleware/HandleInertiaRequests.roc`:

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

If a handler renders a page on a route that doesn't run the Inertia middleware, the request fails with a 500.

<a name="the-root-template"></a>
### The Root Template

On the first visit, the framework renders a full HTML document from `resources/views/app.html`. The template loads the Vite entry and the page component, then writes the Inertia head and the page:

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

Vite builds the React side. `vite.config.ts` uses the Laravel Vite plugin with the entry `resources/js/app.tsx`, the Inertia plugin, React, and Tailwind CSS. During development, `roc run lararoc dev` runs the Vite development server next to the HTTP server, because the starter's [`Procfile.dev`](installation.md#dev-processes) has a `vite` line:

```shell
roc run lararoc dev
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

The props must encode as a JSON object, so you pass a record and each field becomes one prop. The page component receives them as its props:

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

The props type must satisfy `Json.Encodable([])`, which leads to these rules:

- Use `Dec` or an integer type for a number, because an `F32` or `F64` field is a compile error.
- An unsuffixed number literal is a `Dec`, so `7` encodes as `7.0`. Write `7.I64` for an integer.
- A nominal type is a prop only if it has an `encoder_for`.
- A tag, a tuple, and a `Dict` keep the builtin `Json` form, where a tag doesn't encode as `null`. So use [`Nullable`](#nullable-props) for a value that can be missing.
- `Timestamp` has no JSON encoder, so convert it to text first, such as with `to_rfc3339()`.

<a name="nullable-props"></a>
### Nullable Props

`Nullable(a)` is a value or `null`. It has the tags `Null` and `Value(a)`, and it encodes as `null` or the bare value, so the page types a `Nullable(Str)` prop as `string | null`:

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

`Nullable.from_try` maps `Ok(x)` to `Value(x)` and any `Err` to `Null`, so you can turn a `Try` from a session read or `Auth.user!` into a prop.

A bare `Null` needs a type annotation when the compiler cannot infer `a`:

```roc
no_user : Nullable({ id : I64 })
no_user = Null
```

`Nullable` is also the type of a nullable column, so a column such as `body` goes into a prop as it is. For more on columns, see the [models documentation](models.md).

<a name="models-as-props"></a>
### Models as Props

If a model has no hidden column and no `Timestamp` column, add `encoder_for : _` and pass the model as a prop as it is. A model with a hidden column, such as `password`, has no `encoder_for`, so a page can't receive it by mistake. Most models also have `created_at` and `updated_at`, and a `Timestamp` doesn't encode to JSON, so give such a model a method that returns the fields the page needs:

```roc
## The user as a shared prop, without the hidden columns `password` and `remember_token`.
to_prop : User -> { id : I64, name : Str, email : Str }
to_prop = |user| { id: user.id, name: user.name, email: user.email }
```

To pass a paginator, map its items with the same method:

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

The framework adds the props that `share!` returns to every page. In the notes app, that means every page gets `auth.user`, which is `null` for a guest.

`share!` is an effect, so it can read the session, the config, or the logged-in user. The example application shares the application name and a session value:

```roc
share! : Request => Try({ name : Str, status : Nullable(Str) }, Laravel.Error)
share! = |_request| {
	status : Try(Str, [NotFound])
	status = Session.get!("status")
	Ok({ name: Config.app!().name, status: Nullable.from_try(status) })
}
```

If a page prop and a shared prop have the same key, the page prop wins.

On the React side, describe the shared props once and read them with `usePage`:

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

A page flash is one-time data for the next page. It travels outside the props, and the browser history doesn't keep it, so a reload doesn't show it again. Add a page flash with `.flash(key, value)` on a redirect or a page, where the value is anything that encodes as JSON:

```roc
Redirect.route("notes.show", { note: note.id })
	.flash("toast", success("Note created."))
	|> Ok
```

If you flash the same key twice, the last value wins. If you add a page flash on a route without the Inertia middleware, the request fails with a framework failure.

A session flash works differently: `Session.flash!` writes to the session, and a page sees that value only if `share!` copies it into a prop, as the [session documentation](session.md) shows.

<a name="showing-a-toast"></a>
### Showing a Toast

The notes app sends a toast after each write under the page flash key `toast`. You choose the shape of a toast, and the notes app builds it with a helper:

```roc
success : Str -> { type : Str, message : Str }
success = |message| { type: "success", message }
```

On the React side, `AppLayout` mounts the [kit](#the-starter-kit-components) `Toaster` from `components/ui/sonner.tsx`. Its `use-flash-toast` hook reads `flash.toast` as `{ type, message }` and shows the toast:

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

In a feature test, check a page flash with `page.flash`:

```roc
.assert_inertia!(|page| page.flash("toast", { type: "success", message: "Note created." }))
```

<a name="validation-errors"></a>
## Validation Errors

Every page gets an `errors` prop. If the input fails the rules, the framework redirects back, and the next page gets the first message for each field under `errors`, keyed by field name. A form built with `useForm` reads them:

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

For how to write the rules, see the [validation documentation](validation.md).

<a name="error-pages"></a>
## Error Pages

The `error_page` field of `Inertia.middleware` sets the page component that shows an HTTP error, such as a 403 or a 404. The field has no default, so you always write it. To use the framework error views instead, pass an empty string.

The error page gets the prop `error: { status, message }` and the shared props:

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

If a policy denies an action, the framework renders this page with the message "This action is unauthorized.". For how to write a policy, see the [authorization documentation](authorization.md).

<a name="the-starter-kit-components"></a>
## The Starter Kit Components

The starter application has no component kit, but the pages of the [notes app](https://github.com/Pixelsprout/lararoc/tree/main/examples/notes-app) use shadcn-style components built on `@ui-sdk/react`, such as the button, card, dialog, input, sidebar, and `Toaster`. They live in `resources/js/components/ui`, and `components.json` holds the shadcn configuration.

> [!NOTE]
> These components import `@ui-sdk/react` instead of Radix, but `npx shadcn add` installs a component from the default shadcn registry, which uses Radix. So if you add a component that way, check that it matches the others.
