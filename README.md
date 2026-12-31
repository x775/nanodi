# nanodi

A lightweight macOS menu-bar player for [Digitally Imported (di.fm)](https://www.di.fm),
with optional Last.fm scrobbling. Website: [nanodi.app](https://nanodi.app).

nanodi is an independent app, not an official Digitally Imported product. It
uses di.fm with DI's permission.

## Installing

You need macOS 14 (Sonoma) or later, on an Apple Silicon or Intel Mac, and a
di.fm Premium subscription.

1. Download `nanodi-<version>.zip` from the
   [Releases](https://github.com/x775/nanodi/releases) page and open it.
2. Move `nanodi.app` to your Applications folder.
3. Open it. nanodi isn't notarised by Apple, so the first time macOS says it cannot verify the app. Click **Done**, then open **System Settings → Privacy & Security**, scroll down to the message about nanodi and click **Open Anyway**. Confirm with your password or Touch ID.

   If you are comfortable with the terminal, this does the same:

   ```sh
   xattr -dr com.apple.quarantine /Applications/nanodi.app
   ```

4. nanodi lives in the menu bar (look for the radio icon); it has no Dock icon
   or window. Click the icon and paste your di.fm listen key, which you can find
   in your di.fm account settings.

If you cannot see the icon, your menu bar may be too full.

## Updating

nanodi does not check for updates automatically. To hear about new versions, use
**Watch → Custom → Releases** on this repository. To update, replace the app in
Applications with the new one; you will need to click **Open Anyway** again, and
your settings are kept.

## Last.fm scrobbling

Scrobbling is optional. In the menu, click the "not scrobbling" line, then
**Log in with Last.fm**: your browser opens Last.fm, where you sign in with
your own account and approve nanodi.

nanodi contains no Last.fm API credentials, so building from source needs no
Last.fm setup. Last.fm calls go through a small nanodi service
(`lastfm.nanodi.app`) that holds the app's API key and shared secret, signs
each request and forwards it to Last.fm. Your Last.fm session key and the
tracks you scrobble pass through that service on their way to Last.fm. No
requests are logged. The [privacy page](https://nanodi.app/privacy/) lists
everything nanodi stores and sends.

## Building

Requires the Swift toolchain (Swift 6.3+) and macOS 14+. The Command Line
Tools are enough; Xcode isn't needed.

```sh
make run      # build and launch
make build    # just build
```

To build a release, run `scripts/build-app.sh`. It builds a universal (Apple
Silicon + Intel) `nanodi.app`, ad-hoc signs it and zips it, all in `.build/`.

The website lives in `site/`: plain static files with no build step.
