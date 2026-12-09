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

An event is a named value that the app dispatches to say that something happened. A listener is a function that runs when one event is dispatched. Events let one part of the app react to another part without a direct call between them.

Laravel finds the listeners of an event from the type in each listener's signature. In lararoc, an event states its name, and the bootstrap file lists each listener.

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

The event crosses the [host](installation.md#meet-lararoc) as JSON. `encoder_for` and `parser_for` let the platform write and read it, so each field must be a type that JSON can hold.

<a name="event-names"></a>
### Event Names

The host routes an event to its listeners by its name. Give each event type its own name.

The Application check rejects an event with an empty name. The platform cannot detect two event types with the same name. If two types share a name, a listener of one type cannot read the payload of the other, and the dispatch returns `Err(Framework(failure))`.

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

An event can have several listeners. An event with no listener is legal.

<a name="listener-order"></a>
### Listener Order

The listeners of one event run in the order of the `events` list. In this list, `first!` runs before `second!` for an `Ordered` event, and the two `Refused` listeners do not affect them:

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

`Event.dispatch!` accepts an event value and runs each listener of that event:

```roc
Event.dispatch!(ExampleEvent.{ id: 1 })?
```

The listeners run inline, one after another, before `Event.dispatch!` returns. Each listener runs inside the unit of work of its dispatcher, such as the request or the command. A dispatch of an event with no listener does nothing and returns `Ok({})`.

Queued listeners do not exist in lararoc.

<a name="stopping-the-dispatch"></a>
### Stopping the Dispatch

If a listener returns an `Err`, the later listeners of that event do not run. The `Err` is the result of `Event.dispatch!`. An `Abort` or a `Framework` error keeps its tag. A `MissingEnv(name)` comes back as a `Framework` error with the message `missing env NAME`. In the list above, `refuse!` returns `Err(Abort(422))`, so `after_refusal!` does not run:

```roc
refuse! : Refused => Try({}, Laravel.Error)
refuse! = |_event| Err(Abort(422))
```

`Event.dispatch!(Refused.{ reason: "no-stock" })` returns `Err(Abort(422))`. If a route handler passes the result up with `?`, the request gets the 422.

<a name="listeners-and-database-transactions"></a>
### Listeners and Database Transactions

A listener that runs inside `DB.transaction!` joins that transaction. If the transaction rolls back, the writes of the listener roll back too:

```roc
result = DB.transaction!(|| {
	Event.dispatch!(Ordered.{ label: "tx" })?
	Err(Abort(409))
})
```

Here the listeners of `Ordered` write rows, and the transaction body then returns `Err(Abort(409))`. The rows of the listeners are not in the database after the rollback. The [database documentation](database.md#database-transactions) describes `DB.transaction!`.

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

There is no event fake. The listeners always run.
