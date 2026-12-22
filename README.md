# Jammify

Flutter shell around https://jammify-music.vercel.app that keeps music playing in the background and with the screen off.

Unofficial app, not affiliated with or endorsed by Jammify. See [License](#license).

## Download

Get the latest files from the [Releases page](https://github.com/fmarais/jammify/releases/latest).

- **Android 7 or newer:** download the `.apk`, open it, and allow installs from your browser if asked.
- **iPhone, iOS 15 or newer:** the `.ipa` is unsigned, so it can't be installed directly. Sign it with your own Apple ID using [AltStore](https://altstore.io) or [Sideloadly](https://sideloadly.io). With a free Apple ID it has to be refreshed every 7 days.

## Added features

### 1. Streaming quality

The site always streams at 320 kbps and has no setting to change it. The app adds one to the site's settings page, under **Audio Settings > Streaming quality**, to save mobile data:

| Option | Data per hour (approx.) |
|---|---|
| High (320k), the default | 145 MB |
| Medium (160k) | 74 MB |
| Low (96k) | 44 MB |

- It switches mid-song and carries on from the same spot, after a short silence while the new version loads.
- If a song isn't available in the chosen quality, it plays at 320k instead.
- The choice is saved on the device only. It doesn't apply to YouTube content.

### 2. Clear sound in the background (Android)

**Problem:** music turned grainy and scratchy as soon as the app was in the background.

**Why:** the site runs all music through an effects engine (EQ, 3D audio, reverb), even when the effects are off. That engine has to deliver sound in small chunks, on time. Android gives background apps less processing power, so chunks arrived late and left tiny gaps. On a Samsung test phone, about 0.27 seconds of sound was lost in every 20.

**Fix:** the app asks for a larger audio buffer (8,192 frames, about 0.17 seconds, the most the browser engine allows). Each chunk now has more time to be ready. The same phone then had no dropouts in 48 seconds of background playback. The only cost is that effect changes may take a fraction of a second longer to be heard.

## How it works

- `lib/main.dart`: full-screen web view, back button and offline retry.
- `lib/media_handler.dart`: Android media notification and lock screen controls.
- `assets/media_session_bridge.js`: forwards the site's `navigator.mediaSession` calls to the app and enlarges the audio buffer. Android only, because WKWebView supports it natively.
- `assets/streaming_quality.js`: adds the "Streaming quality" option to the site's settings page.
- iOS background playback uses the `audio` background mode and the playback audio session set in `AppDelegate.swift`.

## Build

```sh
flutter build apk --release   # build/app/outputs/flutter-apk/app-release.apk
flutter run --release         # install on a connected phone
```

Android release builds are signed with the key described in `android/key.properties` (`storeFile`, `storePassword`, `keyAlias`, `keyPassword`), which is not in git. Without that file they use the local debug key, which is fine for personal devices only.

## License

The code in this repository is available under the [MIT License](LICENSE).

That covers this app only. The Jammify website, its name and its content belong to their respective owners. The app loads the live website and includes none of its source code or music.
