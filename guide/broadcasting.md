# Broadcasting

- [Introduction](#introduction)
- [Configuration](#configuration)
- [Authorizing Channels](#authorizing-channels)
    - [Defining Channels](#defining-channels)
    - [Registering Channels](#registering-channels)
    - [The Authorization Request](#the-authorization-request)

<a name="introduction"></a>
## Introduction

A channel is a named stream of broadcast messages that a browser can subscribe to. A browser can subscribe to a private channel only if the channel's authorize function allows it. You write that function in Roc, and the framework calls it for each subscription request.

Presence channels and broadcasting an event from the app aren't supported yet, so lararoc only authorizes subscriptions to private channels.

<a name="configuration"></a>
## Configuration

Channel authorization needs a Reverb connection, so set `BROADCAST_CONNECTION` and the Reverb keys in `.env`:

```ini
BROADCAST_CONNECTION=reverb
REVERB_APP_ID=my-app
REVERB_APP_KEY=my-app-key
REVERB_APP_SECRET=my-app-secret
REVERB_HOST=localhost
REVERB_PORT=8080
REVERB_SCHEME=http
```

The starter's `.env.example` sets `BROADCAST_CONNECTION=log` instead, and with the `log` connection the framework refuses every subscription with 403.

<a name="authorizing-channels"></a>
## Authorizing Channels

<a name="defining-channels"></a>
### Defining Channels

Keep the channels in `routes/Channels.roc`. `Channel.private` accepts the channel name and the authorize function:

```roc
import pf.Channel

Channels := [].{
	routes : List(Channel)
	routes = [
		Channel.private("example-channel", |_request| Ok(Bool.True)),
	]
}
```

The authorize function has the type `Request => Try(Bool, Laravel.Error)`, and it reads the subscription request with the same pure accessors as a route handler, such as `header`, `input`, and `route`. For what each accessor returns, see the [requests documentation](requests.md). The result decides whether the browser can subscribe:

| Result | Response |
| --- | --- |
| `Ok(Bool.True)` | 200, with the signed subscription |
| `Ok(Bool.False)` | 403 |
| `Err(error)` | The same response as an `Err` from a route handler |

> [!WARNING]
> The [host](installation.md#meet-lararoc) doesn't give an authorize function the request context yet, so `request.validate!` and `request.validate_with!` fail inside it. The `Auth` effects work there only if the `web` group has a Roc middleware.

<a name="registering-channels"></a>
### Registering Channels

List the channels in the `channels` field of `Application.Routing`:

```roc
import routes/Channels

application : Application
application = Application.{
	routing: Application.Routing.{
		web: Web.routes,
		channels: Channels.routes,
	},
	# ...
}
```

The [application check](structure.md#the-application-check) rejects a channel with an empty name, and two channels with the same name.

<a name="the-authorization-request"></a>
### The Authorization Request

For each private channel, the browser client sends the socket ID and the channel name, with a `private-` prefix, to the framework route `POST /broadcasting/auth`. This `curl` command sends the same request:

```shell
curl -X POST \
  -H 'Sec-Fetch-Site: same-origin' \
  --data-urlencode 'socket_id=1234.5678' \
  --data-urlencode 'channel_name=private-example-channel' \
  http://localhost:8000/broadcasting/auth
```

If the channel name matches no channel in the list, the request gets 403.
