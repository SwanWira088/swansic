# SWANSIC • 0.1.0

Flutter Android starter project. Purple / Obsidian Black / Burgundy Leather.

## Setup on Windows

This ZIP is a starter source overlay, not a compiled APK. `setup.ps1` generates a fresh Flutter Android scaffold using your installed SDK, then copies the supplied source code and manifest. It never overwrites an existing target folder. Extract ZIP, open that directory in VS Code or PowerShell and run:

```powershell
powershell -ExecutionPolicy Bypass -File .\setup.ps1
cd "$HOME\StudioProjects\swansic"
code .
```

`Bypass` here applies only to the launched PowerShell process. Review setup.ps1 before running. For another destination use `-Target "C:\path\swansic"`. If installation stops after generating the target, do not rerun over it; inspect the error and run `flutter pub get` in that folder as appropriate.

## Launch / verify

Start Android Studio > Tools > Device Manager > start an Android virtual device. Alternatively use a physical Android device with USB debugging.

```powershell
flutter devices
flutter analyze
flutter test
flutter run
```

When more than one device is available use `flutter run -d <android-device-id>` (replace placeholder with real device ID). Press `r` in the run terminal for hot reload. For a local installable APK, after successful tests:

```powershell
flutter build apk --release
```

APK: `build/app/outputs/flutter-apk/app-release.apk`. Default Flutter development signing is for personal testing only; configure a private release signing key for distribution.

## Code
- `lib/main.dart`: design tokens, glass component, ambient animation, Home, Search, Library, Now Playing.
- `lib/music.dart`: public Audius catalog API, player, local library, history, playlists.
- `android/app/src/main/AndroidManifest.xml`: internet and background audio service configuration.
- `test/track_test.dart`: basic metadata and URI tests.

The app plays public streamable tracks via Audius official endpoints, not YouTube or Spotify extraction. API access is subject to rate limits and creator permissions; not all commercial tracks are available. Optional public read API key for catalog requests: `flutter run --dart-define=AUDIUS_API_KEY=YOUR_PUBLIC_API_KEY`. Do not embed an API secret. Streaming endpoints remain public and may be restricted independently. No download, subscription, or ad-bypass functions. Favorites, history and playlists are local metadata only, not offline audio. Network errors are surfaced with retry.

Background media playback uses just_audio_background. Ambient light is decorative and responds to playback state, not to audio frequencies. No synchronized lyrics, equalizer or account sync yet. The launcher icon is the generated Flutter default unless customized later.

Validation status: source and setup packaged; Android SDK / Flutter are not installed in the authoring environment, so flutter analyze/test/build and live API playback have not been executed here. Run the verification commands on Windows.

References: https://docs.audius.co/api/ ; https://pub.dev/packages/just_audio_background ; https://docs.flutter.dev/deployment/android
