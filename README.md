# nanodi

A lightweight macOS menu-bar player for [Digitally Imported (di.fm)](https://www.di.fm),
with optional Last.fm scrobbling.

## Building

Requires the Swift toolchain (Swift 6.3+) and macOS 14+.

```sh
make run      # configure Last.fm (first run only), build, and launch
make build    # just build
```

On the first build you'll be prompted for Last.fm credentials (see below).
You can re-run that step any time with `make setup`.

## Last.fm setup

Scrobbling needs a Last.fm API application — **each person who builds from
source supplies their own.** The credentials live in
`Sources/nanodi/Secrets.swift`, which is git-ignored and never committed.

1. Register an app at <https://www.last.fm/api/account/create> to get an
   **API key** and **shared secret**.
2. Run `make setup` (or just `make run`) and paste them when prompted.

   Prefer to do it by hand? Copy the template instead:

   ```sh
   cp Sources/nanodi/Secrets.swift.example Sources/nanodi/Secrets.swift
   # then edit Secrets.swift and fill in your key + secret
   ```

If you skip this, the app still runs — you just won't be able to scrobble.

> **Note on secrets:** in any distributed native app these values are embedded
> in the shipped binary and are technically recoverable. That's inherent to a
> client-only Last.fm app (there's no server to keep them on). Use a dedicated
> API key and don't reuse the secret elsewhere.
