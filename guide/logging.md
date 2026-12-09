# Logging

- [Introduction](#introduction)
- [Writing Log Messages](#writing-log-messages)
    - [Log Levels](#log-levels)
    - [Fields](#fields)
- [Configuration](#configuration)
    - [The JSON Format](#the-json-format)
- [Logging in Tests](#logging-in-tests)

<a name="introduction"></a>
## Introduction

The `Log` module writes a message and its fields to the application log. The [host](installation.md#meet-lararoc) passes each call to the framework logger, which writes the line to the channels that `.env` names. Each line from a request also carries the request's ID, method, path, and route.

<a name="writing-log-messages"></a>
## Writing Log Messages

Import `pf.Log` and call one of the level effects with a message and a record of fields. The example application logs from an event listener:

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

A log effect returns `{}`, not a `Try`. It cannot fail, so you write no `?` after it.

<a name="log-levels"></a>
### Log Levels

The `Log` module has one effect for each level:

| Effect | Level |
| --- | --- |
| `Log.debug!(message, fields)` | `debug` |
| `Log.info!(message, fields)` | `info` |
| `Log.warn!(message, fields)` | `warning` |
| `Log.error!(message, fields)` | `error` |

Laravel's `notice`, `critical`, `alert`, and `emergency` levels aren't supported yet.

<a name="fields"></a>
### Fields

The fields are a plain record. Any record that satisfies `Json.Encodable([])` works. Pass `{}` for no fields:

```roc
Log.info!("Proof log line", { id: 7.U64, name: "proof" })
Log.warn!("Cache is cold", {})
```

An unsuffixed number literal in the fields is a `Dec` and writes `7.0`. Give an integer literal a suffix, such as `7.U64`.

<a name="configuration"></a>
## Configuration

The framework reads the log settings from `.env`:

| Variable | Use | Default |
| --- | --- | --- |
| `LOG_LEVEL` | The lowest level that is written. `RUST_LOG` wins when it is set. | `info` |
| `LOG_FORMAT` | `text` or `json`. | `text` |
| `LOG_CHANNEL` | The channels that receive each line, such as `stderr` or `daily,stderr`. | `stderr` |
| `LOG_DAILY_DAYS` | The number of days of files that the `daily` channel keeps. | `14` |

The `daily` channel writes its files to `storage/logs`. The starter `.env.example` sets `LOG_CHANNEL=stderr` and `LOG_LEVEL=info`, so a `Log.debug!` line is not written.

The `Log` module writes on the target `app`. `LOG_LEVEL` also accepts a filter, so you can write the debug lines of the application and keep the framework at `info`:

```shell
LOG_LEVEL=info,app=debug
```

The [configuration documentation](configuration.md) describes the `.env` file.

<a name="the-json-format"></a>
### The JSON Format

With `LOG_FORMAT=json`, each line is one JSON object. The fields of a `Log` call arrive as JSON text in one field named `fields`, not as separate fields:

```json
{"time":"2026-11-26T01:34:45.210307Z","level":"info","message":"Proof log line","target":"app","request":{"id":"7b8b...","method":"GET","path":"/api/log","route":"/api/log"},"fields":{"fields":"{\"id\":7,\"name\":\"proof\"}"}}
```

The level, the message, and the request object are normal JSON values. To read the fields in a log tool, parse `fields.fields` a second time. With `jq`, write `.fields.fields | fromjson`.

<a name="logging-in-tests"></a>
## Logging in Tests

A log effect writes nothing in a feature test. You cannot assert on a log line, and a test run does not fill the log. The [testing documentation](testing.md) describes the feature tests.
