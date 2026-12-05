# Nullable is a platform type

A page often needs a prop that is a value or `null`, such as the `status` shared prop of `example-app`. The Roc builtin `Json` has no null for a tag union: on Roc 0.1.0 it encodes `Some("x")` as `{"Some":"x"}` and `None` as the string `"None"`. So the platform has a module `Nullable` with the nominal type `Nullable(a)`, the tags `Null` and `Value(a)`, and its own `encoder_for`, which writes `null` or the bare value. `Nullable.from_try` maps `Ok(x)` to `Value(x)` and any `Err` to `Null`. The type serves `Inertia.render`, shared props, and `Response.json`. We chose this because a probe proved it on Roc 0.1.0 and because the page then reads `string | null`, the same as with the Rust port.

## Considered options

- **The host rewrites `"None"` and `{"Some": x}` in the parsed JSON.** No new type in the app. Rejected: a real string `"None"` or a real object with one key `Some` becomes a different value.
- **A platform encoding in place of the builtin `Json`.** The platform controls every shape, tags included. Rejected: it is unproven on Roc 0.1.0 and much larger than one type.
- **Leave the builtin form.** Rejected: each page must then decode `"None"` and `{"Some": x}`, so the frontend does not stay as it is.

## Consequences

- A bare `Nullable.Null` needs a type annotation when the compiler cannot infer `a`.
- Props must satisfy `Json.Encodable([])`. An `F32` or `F64` field is a compile error; an app uses `Dec` or an integer type.
- A nominal type is a prop only if it defines `encoder_for`. Tags, tuples, and `Dict` keep the builtin `Json` form.
