# Test server

A server that stands in for Spotify. Its base URL looks like `http://127.0.0.1:8080/6F1C`, with a path that is different for each test. All paths below follow it.

## Web API

Paths under `/v1` behave like the same paths under `https://api.spotify.com/v1`.

## Renewal

`/api/token` behaves like `https://accounts.spotify.com/api/token`.

## Spotify app

Paths under `/app` stand in for the Spotify app on this iPhone. Every request is a `POST` without a body.

| Request | Stands for |
|---|---|
| `/app/authorize` | Opening the Spotify app to ask for access, without starting music |
| `/app/authorize?uri=<uri>` | Opening the Spotify app to ask for access and play the song |
| `/app/connect` | Connecting to the Spotify app |
| `/app/play?uri=<uri>` | Playing a song |
| `/app/pause` | Pausing |
| `/app/resume` | Resuming |

### Response to `authorize`

| Status | Meaning |
|---|---|
| 200 with `{"access_token": "token", "refresh_token": "refresh"}` | Access is granted. `refresh_token` is left out if the request names a song |
| 403 | The user refused access |
| Any other | The Spotify app is not installed |

### Response to the other requests

Status 200 returns the song that is loaded after the request:

```json
{"title": "One", "artist": "Artist", "is_paused": false}
```

Any other status means the request failed.
