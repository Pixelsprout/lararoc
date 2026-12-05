# An event states its name, and the bootstrap file lists each listener

Laravel finds listeners by the type of the event in their signature, and `laravel-rust` does it with `#[derive(Event)]`, `#[listener]`, and `inventory` records. The framework keys an event by its Rust type, and the host has one Rust type for every Roc event, so the host routes by a name. A Roc event is a nominal record in `events/ExampleEvent.roc` that states its name, `name = || "example-event"`, next to `encoder_for : _` and `parser_for : _`. A listener is a plain function, `handle! : ExampleEvent => Try({}, Error)`, in `listeners/`. The bootstrap file lists each listener, `events: [Event.listen(Example.handle!)]`, and `Event.listen` reads the name from the argument type of the listener. We chose this because Roc has no discovery and cannot read a type name, and the name entry is the same mechanism as `table = || "users"` on a model.

## Considered options

- **Automatic discovery.** The Rust port's form. Rejected: Roc has no `inventory` and no reflection, and ADR 0001 already makes each registration an explicit field.
- **The name on the registration.** `Event.listen("example-event", Example.handle!)`. Rejected: `Event.dispatch!` also needs the name, so the app would state it at each dispatch or a second time.
- **One listener function for the app that matches on a tag union of events.** Rejected: it does not read as Laravel, and each new event changes one central type.

## Consequences

- Every event file shows three fixed lines: `name`, `encoder_for : _`, and `parser_for : _`. The payload crosses the host as JSON.
- `Event.dispatch!(ExampleEvent.{ id: 1 })` has the type `event => Try({}, Error)`. It runs each listener of the event inline, in list order, before it returns. An `Err` from a listener stops the later listeners and is the result of the dispatch.
- A listener runs inside the unit of work of its dispatcher. A listener inside `DB.transaction!` joins that transaction.
- Several listeners for one event are legal. A dispatch of an event with no listener does nothing.
- The Application check reports an empty event name.
- Two event types can state the same name, and the platform cannot detect it. The listener of the other type fails to read the payload, and the dispatch returns `Framework(failure)`. The convention is one name for each event type.
- Queued listeners and typed broadcast events do not exist for an app.
- The framework's event fakes see one event type for all Roc events.
- The host registers each Roc listener with `listen_at_dispatch`. A plain `listen` listener waits for the outermost commit and is discarded on a rollback, so it breaks the inline rule above. Proven in `prototype/auth-events-channels/`.
- `Log` fields reach `tracing` as one JSON value under one field. A `tracing` field needs a static name, so the host cannot name a field from a Roc record at run time. The level, the message, and the request fields are correct.
