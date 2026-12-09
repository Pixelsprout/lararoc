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

The `Log` module writes a message and its fields to the application log. The [host](installation.md#meet-lararoc) passes each call to the framework logger, which writes the line to each channel set in `.env`. A line written during a request also carries the request's ID, method, path, and route, so you can find every line from one request.

<a name="writing-log-messages"></a>
## Writing Log Messages

Import `pf.Log` and call the effect for a level, such as `Log.info!`, with a message and a record of fields. This event listener from the example application logs each event it receives:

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

A log effect can't fail, so it returns `{}` instead of a `Try`.

<a name="log-levels"></a>
### Log Levels

The `Log` module has one effect for each level:

| Effect | Level |
| --- | --- |
| `Log.debug!(message, fields)` | `debug` |
| `Log.info!(message, fields)` | `info` |
| `Log.warn!(message, fields)` | `warning` |
| `Log.error!(message, fields)` | `error` |

The `notice`, `critical`, `alert`, and `emergency` levels aren't supported yet.

<a name="fields"></a>
### Fields

The fields can be any record that satisfies `Json.Encodable([])`, and `{}` means no fields:

```roc
Log.info!("Proof log line", { id: 7.U64, name: "proof" })
Log.warn!("Cache is cold", {})
```

An unsuffixed number literal in the fields is a `Dec`, so `7` logs as `7.0`. To log an integer, give the literal a suffix, such as `7.U64`.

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

The `Log` module writes to the target `app`, and `LOG_LEVEL` also accepts a filter by target. So you can turn on debug lines for your application and keep the framework at `info`:

```shell
LOG_LEVEL=info,app=debug
```

For how the `.env` file works, see the [configuration documentation](configuration.md).

<a name="the-json-format"></a>
### The JSON Format

With `LOG_FORMAT=json`, each line is one JSON object. The fields from a `Log` call don't get their own keys, though: they arrive as one string of JSON text at `fields.fields`:

```json
{"time":"2026-11-26T01:34:45.210307Z","level":"info","message":"Proof log line","target":"app","request":{"id":"7b8b...","method":"GET","path":"/api/log","route":"/api/log"},"fields":{"fields":"{\"id\":7,\"name\":\"proof\"}"}}
```

The level, the message, and the request object are normal JSON values, but a log tool has to parse `fields.fields` a second time to read your fields. With `jq`, write `.fields.fields | fromjson`.

<a name="logging-in-tests"></a>
## Logging in Tests

A log effect writes nothing in a feature test, so a test run doesn't fill the log. Assertions on log lines aren't supported yet. For how feature tests run, see the [testing documentation](testing.md).
