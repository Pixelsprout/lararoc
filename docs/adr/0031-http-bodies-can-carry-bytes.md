# HTTP bodies can carry bytes

A text field loses invalid UTF-8, and binary protocols need every byte. The Platform uses `List(U8)` for `Request.bytes!` and `Response.bytes`. The Host passes the list across the ABI separately from JSON metadata.

## Considered options

- Base64 in form fields requires a second encoding and changes the size that Laravel checks.
- A field in every Request would copy the body into Roc for each dispatch function, even for a handler that never reads it.

## Consequences

The hosted effect uses the request context of [ADR 0005](0005-effects-re-enter-the-laravel-context.md). Laravel checks the limits and keeps the loaded body. Middleware can read it before the handler without draining the input stream. Multipart uploads have no replayable body, so the effect returns a framework failure with status 415.

The App sets the media type. The Host has no CBOR dependency. Release the regenerated glue and the Platform together.
