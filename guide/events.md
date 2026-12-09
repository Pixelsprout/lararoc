# Events

- [Introduction](#introduction)
- [Defining Events](#defining-events)
    - [Event Names](#event-names)
- [Defining Listeners](#defining-listeners)
- [Registering Listeners](#registering-listeners)
    - [Listener Order](#listener-order)
- [Dispatching Events](#dispatching-events)
    - [Stopping the Dispatch](#stopping-the-dispatch)
    - [Listeners and Database Transactions](#listeners-and-database-transactions)
- [Testing Events](#testing-events)

<a name="introduction"></a>
## Introduction

An event is a named value that the app dispatches to say that something happened. A listener is a function that runs each time its event is dispatched, so one part of the app can react to another without calling it directly.

Each event type states its own name, and you register every listener in the [bootstrap file](structure.md#the-bootstrap-file), `main.roc`.

<a name="defining-events"></a>
## Defining Events

Put each event in a file in `events/`. An event is a nominal record with three fixed entries: `name`, `encoder_for : _`, and `parser_for : _`.

```roc
ExampleEvent := { id : U64 }.{
	name = || "example-event"
	encoder_for : _
	parser_for : _
}
```

The event passes through the [host](installation.md#meet-lararoc) as JSON, so each field must be a type that JSON can hold. `encoder_for : _` and `parser_for : _` ask the compiler to write the code that converts the event to JSON and back.

<a name="event-names"></a>
### Event Names

The host matches events to listeners by name, so give each event type its own name.

The [application check](structure.md#the-application-check) rejects an event with an empty name, but it can't catch two event types with the same name. If two types share a name, dispatching one also runs the listeners of the other, which can't read its payload, so `Event.dispatch!` returns `Err(Framework(failure))`.

<a name="defining-listeners"></a>
## Defining Listeners

Put each listener in a file in `listeners/`. A listener is a plain function that accepts the event and returns `Try({}, Laravel.Error)`:

```roc
import pf.Laravel
import pf.Log
import ../events/ExampleEvent as ExampleEvent

Example := [].{
	handle! : ExampleEvent => Try({}, Laravel.Error)
	handle! = |event| {
		Log.info!("Example event received", { id: event.id })
		Ok({})
	}
}
```

A listener can run hosted effects, such as `Log.info!` or a model verb.

<a name="registering-listeners"></a>
## Registering Listeners

List each listener in the `events` field of the Application. `Event.listen` accepts the listener and reads the event name from the type of the listener's argument:

```roc
import pf.Event
import listeners/Example

application : Application
application = Application.{
	# ...
	events: [Event.listen(Example.handle!)],
}
```

An event can have several listeners, or none.

<a name="listener-order"></a>
### Listener Order

An event's listeners run in the order of the `events` list, and listeners for other events in between don't change that. In this list, `first!` runs before `second!` for an `Ordered` event:

```roc
events: [
	Event.listen(Writers.first!),
	Event.listen(Writers.refuse!),
	Event.listen(Writers.second!),
	Event.listen(Writers.after_refusal!),
],
```

<a name="dispatching-events"></a>
## Dispatching Events

`Event.dispatch!` accepts an event value and runs its listeners:

```roc
Event.dispatch!(ExampleEvent.{ id: 1 })?
```

The listeners run one after another, and `Event.dispatch!` returns once they have all finished. They run inside the request or the command that dispatched the event. If the event has no listeners, `Event.dispatch!` does nothing and returns `Ok({})`.

Queued listeners aren't supported yet.

<a name="stopping-the-dispatch"></a>
### Stopping the Dispatch

If a listener returns an `Err`, the listeners after it don't run, and `Event.dispatch!` returns that `Err`. An `Abort` or a `Framework` error comes back with the same tag, but a `MissingEnv(name)` comes back as a `Framework` error with the message `missing env NAME`. In the list above, `refuse!` returns `Err(Abort(422))`, so `after_refusal!` never runs:

```roc
refuse! : Refused => Try({}, Laravel.Error)
refuse! = |_event| Err(Abort(422))
```

So `Event.dispatch!(Refused.{ reason: "no-stock" })` returns `Err(Abort(422))`, and if a route handler passes that up with `?`, the request gets the 422.

<a name="listeners-and-database-transactions"></a>
### Listeners and Database Transactions

If you dispatch an event inside `DB.transaction!`, its listeners join the transaction, so their writes roll back with it:

```roc
result = DB.transaction!(|| {
	Event.dispatch!(Ordered.{ label: "tx" })?
	Err(Abort(409))
})
```

Here the `Ordered` listeners write rows, and then the transaction body returns `Err(Abort(409))`, so the transaction rolls back and the rows are gone. For how `DB.transaction!` commits and rolls back, see the [database documentation](database.md#database-transactions).

<a name="testing-events"></a>
## Testing Events

A [feature test](testing.md) can call `Event.dispatch!` in its body and then check the effects of the listeners, for example with the [database assertions](database-testing.md):

```roc
dispatch_runs_the_listeners_in_order : Test
dispatch_runs_the_listeners_in_order = Test.new("dispatch runs the listeners in order", |{}| {
	Event.dispatch!(Ordered.{ label: "a" })?
	Test.assert_database_has!("users", { email: "first-a@example.com" })
	Test.assert_database_has!("users", { email: "second-a@example.com" })
	Ok({})
})
```

Faking events in a test isn't supported yet, so the listeners always run.
