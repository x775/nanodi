<p align="center">
  <img src="assets/icon.png" width="128" alt="nanodi icon">
</p>

<h1 align="center">nanodi</h1>

<p align="center">
  nanodi plays Digitally Imported's channels from the macOS menu bar and optionally scrobbles to Last.fm.<br>
  Stays out of the way and uses minimal resources and battery. Simple, as it should be.
</p>

<p align="center">
  <a href="https://nanodi.app"><img src="site/preview.png" width="592" alt="nanodi open in the macOS menu bar"></a>
</p>

<p align="center"><sub>nanodi is not affiliated with Digitally Imported nor Last.fm.</sub></p>

## Installing

You need macOS 14 or later (Apple Silicon or Intel) and a di.fm Premium subscription.

1. Download the [latest release](https://github.com/x775/nanodi/releases/latest), open the zip and move `nanodi.app` to Applications.
2. Open it. Since nanodi is not notarised, go to **System Settings → Privacy & Security** and click **Open Anyway**.
3. nanodi has no window or Dock icon. Click the radio icon in the menu bar and paste your di.fm listen key, found in your di.fm account settings. If you cannot see the icon, your menu bar may be full.
4. You can optionally link your Last.fm account to scrobble by clicking the "not scrobbling" line.

Please note that nanodi does not automatically update itself. 
You can use the **Watch → Custom → Releases** functionality on this repository to be notified about a new release. 
To update, replace the app and click **Open Anyway** again; your settings are kept. 
Should you encounter any problems, please create an issue.

## Last.fm scrobbling

This functionality is entirely optional.
Scrobbles go through a small nanodi service (`lastfm.nanodi.app`) that signs them with nanodi's Last.fm API key and passes them on. 
No requests are logged.
The [privacy page](https://nanodi.app/privacy/) lists everything nanodi stores and sends.

## Building

If you wish to build locally, please clone the repository and proceed. 
Xcode is not required, though you do need Swift 6.3+ and macOS 14+.
Once cloned, please proceed with either command listed below:

```sh
make run      # build and launch
make build    # just build
```

`scripts/build-app.sh` builds a universal, ad-hoc signed `nanodi.app` and a release zip in `.build/`.
