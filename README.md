# nanodi

A lightweight macOS menu-bar player for [Digitally Imported (di.fm)](https://www.di.fm),
with optional Last.fm scrobbling.

## Building

Requires the Swift toolchain (Swift 6.3+) and macOS 14+.

```sh
make run      # build and launch
make build    # just build
```

## Last.fm scrobbling

Scrobbling is optional. In the menu, click the "not scrobbling" line, then
**Log in with Last.fm**: your browser opens Last.fm, where you sign in with
your own account and approve nanodi.

nanodi contains no Last.fm API credentials, so building from source needs no
Last.fm setup. Its Last.fm calls go through a small nanodi service that holds
the app's API key and shared secret, signs each request and forwards it to
Last.fm. Your Last.fm session key and the tracks you scrobble pass through that
service on their way to Last.fm.
