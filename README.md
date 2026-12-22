# Jammify

Flutter shell around https://jammify-music.vercel.app that keeps music playing in the background and with the screen off.

- `lib/main.dart`: full-screen web view, back button and offline retry.
- `lib/media_handler.dart`: Android media notification and lock screen controls.
- `assets/media_session_bridge.js`: forwards the site's `navigator.mediaSession` calls to the app. Android only, because WKWebView supports it natively.
- `assets/streaming_quality.js`: adds the "Streaming quality" option to the site's settings page.
- iOS background playback uses the `audio` background mode and the playback audio session set in `AppDelegate.swift`.

## Build

```sh
flutter build apk --release   # build/app/outputs/flutter-apk/app-release.apk
flutter run --release         # install on a connected phone
```

Android release builds are signed with the local debug key, which is fine for personal devices only.
