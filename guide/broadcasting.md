# Broadcasting

- [Introduction](#introduction)
- [Configuration](#configuration)
- [Authorizing Channels](#authorizing-channels)
    - [Defining Channels](#defining-channels)
    - [Registering Channels](#registering-channels)
    - [The Authorization Request](#the-authorization-request)

<a name="introduction"></a>
## Introduction

A channel is a named stream of broadcast messages that a browser can subscribe to. A private channel has an authorize function that accepts or refuses one subscription. In lararoc you write the authorize function of each private channel in Roc, and the framework answers the subscription request with it.

lararoc supports only private channels and their authorization. An app cannot broadcast an event yet, and presence channels do not exist.

<a name="configuration"></a>
## Configuration

Channel authorization needs a Reverb connection. Set `BROADCAST_CONNECTION` and the Reverb keys in `.env`:

```ini
BROADCAST_CONNECTION=reverb
REVERB_APP_ID=my-app
REVERB_APP_KEY=my-app-key
REVERB_APP_SECRET=my-app-secret
REVERB_HOST=localhost
REVERB_PORT=8080
REVERB_SCHEME=http
```

The `.env.example` file of the starter sets `BROADCAST_CONNECTION=log`. With the `log` connection, the framework refuses every subscription with 403.

<a name="authorizing-channels"></a>
## Authorizing Channels

<a name="defining-channels"></a>
### Defining Channels

Keep the channels in `routes/Channels.roc`, as Laravel keeps them in `routes/channels.php`. `Channel.private` takes the channel name and the authorize function:

```roc
import pf.Channel

Channels := [].{
	routes : List(Channel)
	routes = [
		Channel.private("example-channel", |_request| Ok(Bool.True)),
	]
}
```

The authorize function has the type `Request => Try(Bool, Laravel.Error)`. It reads the subscription request with the pure accessors of a route handler, such as `header`, `input`, and `route`. The [requests documentation](requests.md) describes them. The result decides the subscription:

| Result | Response |
| --- | --- |
| `Ok(Bool.True)` | 200, with the signed subscription |
| `Ok(Bool.False)` | 403 |
| `Err(error)` | The same response as an `Err` from a route handler |

> [!WARNING]
> The host does not yet give an authorize function the request context. `request.validate!` and `request.validate_with!` fail in it. The `Auth` effects work only when the `web` group has a Roc middleware, and fail in an application without one.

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

The Application check rejects a channel with an empty name and two channels with the same name.

<a name="the-authorization-request"></a>
### The Authorization Request

The browser client asks the framework route `POST /broadcasting/auth` for each private channel. It sends the socket ID and the channel name with the `private-` prefix:

```shell
curl -X POST \
  -H 'Sec-Fetch-Site: same-origin' \
  --data-urlencode 'socket_id=1234.5678' \
  --data-urlencode 'channel_name=private-example-channel' \
  http://localhost:8000/broadcasting/auth
```

A name that matches no channel in the list gets 403.
