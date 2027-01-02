# nanodi Last.fm service

This is the small service behind `lastfm.nanodi.app`.
nanodi uses it to scrobble to Last.fm without shipping nanodi's Last.fm shared secret inside the app.

Last.fm requires every scrobble to be signed with the app's shared secret.
A secret built into the app could be extracted by anyone, so the app instead sends each request here.
The service adds nanodi's API key and signature and passes the request on to Last.fm.
Users still sign in with their own Last.fm account, and their session key stays on their Mac.

## What it does

- `GET /auth?cb=…` redirects to Last.fm's sign-in page with nanodi's API key.
  Only callbacks to `http://127.0.0.1` are accepted, as nanodi receives the sign-in on a one-off local server.
- `POST /2.0/` signs a request and forwards it to Last.fm, returning Last.fm's response unchanged.
  Only `auth.getSession`, `track.updateNowPlaying` and `track.scrobble` are allowed, and bodies are capped at 4 KB.

Nothing is logged or written to disk.
To handle spam, each IP address (or IPv6 /64) may send 20 requests a minute.
An address that sends more is refused for an hour.
The counts are kept in memory only with nothing being written to persistent storage.

## Files

- `lastfm.py` is the service itself. It uses only the Python 3 standard library and listens on `127.0.0.1:8417`.
- `nanodi-lastfm.service` runs it with systemd from `/opt/nanodi/` as a throwaway user, with memory and process limits.
- `nanodi-lastfm.conf` is the nginx site. It terminates HTTPS with a Let's Encrypt certificate named `nanodi-lastfm`, passes the visitor's IP to the service and turns logging off.

## Configuration

The service reads these from `/opt/nanodi/lastfm.env`:

```sh
LASTFM_API_KEY=…
LASTFM_SHARED_SECRET=…
```

Create an API account at https://www.last.fm/api/account/create to get a key and secret.
`PORT` can also be set there to listen somewhere other than 8417; change `proxy_pass` in the nginx site to match.
Keep the file readable by root only (`chmod 600`), as systemd reads it before starting the service.
