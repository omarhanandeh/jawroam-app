# Jawroam app

The Jawroam eSIM app for iOS and Android, built with Flutter. Arabic (RTL) is the default language, and English (LTR) is also supported.

- [docs/PLAN.md](docs/PLAN.md): screens, theme, structure and build order.
- [docs/API.md](docs/API.md): the API contract (`/api/v1/mobile`).
- [docs/TASKS.md](docs/TASKS.md): the MVP task list.

## Running the app

The app talks to either a **mock API** (JSON fixtures in `assets/mock_api/`) or the **real backend**. Two `--dart-define` values choose which:

| Define | Value | Meaning |
|---|---|---|
| `USE_MOCK_API` | `true` or `false` | Use the mock API. |
| `API_BASE_URL` | e.g. `https://api.example.com` | The backend's origin, **without** `/api/v1/mobile` (the app adds it). |

The app uses the mock when `USE_MOCK_API=true`, **or when no `API_BASE_URL` is given**. So a plain `flutter run` uses the mock, and the real API needs a URL.

### With the mock API

```sh
flutter run
```

This is the same as `flutter run --dart-define=USE_MOCK_API=true`. No backend is needed. Error states can be triggered with the test inputs listed in `assets/mock_api/README.md`.

### With the real API

```sh
flutter run \
  --dart-define=USE_MOCK_API=false \
  --dart-define=API_BASE_URL=https://api.example.com
```

Replace the URL with the backend you want, for example staging. `USE_MOCK_API=false` without an `API_BASE_URL` still uses the mock.

### With a local backend (Android, debug builds)

Run the backend on your laptop so it listens on the network (for example `php artisan serve --host=0.0.0.0 --port=8000`), connect the phone or emulator to the same Wi-Fi, and pass the laptop's IP:

```sh
flutter run --debug \
  --dart-define=USE_MOCK_API=false \
  --dart-define=API_BASE_URL=http://<laptop-ip>:<port>
```

Plain `http://` works only in Android **debug** builds: `android/app/src/debug/res/xml/network_security_config.xml` allows cleartext traffic there. Release and profile builds don't include it, so they keep Android's default and refuse cleartext HTTP. On the Android emulator, `http://10.0.2.2:<port>` reaches the laptop's `localhost`. iOS isn't covered: its App Transport Security still blocks plain HTTP.

## Production build

Release builds **refuse to start** on the mock API or without an `https://` `API_BASE_URL`: they show "This build is not configured" with the reason (`AppConfig.releaseProblem`, checked first in `main()`). So a build made without the two values below can't reach a customer looking like the real app.

```sh
# Android (Play): a signed app bundle, see "Release signing (Android)"
flutter build appbundle --release \
  --dart-define=USE_MOCK_API=false \
  --dart-define=API_BASE_URL=https://api.jawroam.com

# iOS (App Store)
flutter build ipa --release \
  --dart-define=USE_MOCK_API=false \
  --dart-define=API_BASE_URL=https://api.jawroam.com
```

For staging, use the staging origin in `API_BASE_URL`. A release build on the mock API (a demo for someone without a backend) needs `--dart-define=ALLOW_MOCK_RELEASE=true`; never upload such a build to a store. Debug and profile builds aren't checked.

## Push notifications

Push (TASKS.md Phase 6) uses Firebase Cloud Messaging, project `jawroam-5a426`. The config files from `flutterfire configure` are committed (`lib/firebase_options.dart`, `android/app/google-services.json`, `ios/Runner/GoogleService-Info.plist`); they aren't secrets.

- **Mock mode and tests never start Firebase.** `main()` calls `Firebase.initializeApp` only for the real API (`lib/core/push/firebase_setup.dart`).
- **Behind `features.push_notifications`** from `/app-config`. While it's `false` the app doesn't ask for permission and gets no FCM token (auto-init is off on both platforms).
- **The app asks after an order** (06): the in-app sheet, then the system prompt. On Android you can also turn notifications on in the phone's settings; the app notices when it comes back to the foreground.
- **Debug builds print the token** to the log as `FCM token: …`, for "Send test message" in the Firebase console.
- **Signing out deletes the FCM token on the phone** (logout, an expired session, a suspended or deleted account), whether or not the server calls got through, so a guest never gets the previous account's pushes. The next sign-in registers a new token.
- **A tapped push opens Order details** for its `order_id` custom data, whatever the `event`.
- **iOS still needs:** the Apple Push Notifications key (`.p8`) uploaded in Firebase → Project settings → Cloud Messaging, and a real iPhone. `Runner.entitlements` has `aps-environment = development`; Xcode switches it to production when it exports for the App Store.

## Crash reporting

Firebase Crashlytics, same project (`lib/core/diagnostics/`). What is sent, and the store declarations, are in [docs/STORE_PRIVACY.md](docs/STORE_PRIVACY.md).

- **Real-API builds only.** Mock mode and tests never start Crashlytics (`crashReporterProvider` is a no-op unless `main()` starts it).
- **Collection is off in debug builds** and on in release and profile builds. Native defaults are off too (`firebase_crashlytics_collection_enabled` in the manifest, `FirebaseCrashlyticsCollectionEnabled` in `Info.plist`), and `main()` turns collection on. A debug run's reports are deleted at the next launch.
- **Reported:** fatal Flutter errors, uncaught async errors, native crashes, plus non-fatals for 5xx API answers and API responses the app can't read. 4xx answers and 503 `maintenance` are not reported.
- **Readable stack traces.** Android: the Crashlytics Gradle plugin uploads R8's `mapping.txt` while `flutter build appbundle --release` runs, so the build needs network access. iOS: the *Upload Crashlytics dSYMs* build phase runs Crashlytics' `run` script for non-Debug builds. If it can't find the script, it prints a warning and the build still passes. Dart frames are readable as long as you don't build with `--obfuscate`. If you ever do, add `--split-debug-info=build/symbols` and upload the symbols with `firebase crashlytics:symbols:upload --app=<app id> build/symbols`.
- **Test crash (debug builds, real API):** in حسابي, long-press the version line at the bottom. Pick *Native crash*, *Dart exception* or *Non-fatal*, then fully close the app and open it again (the same debug build, real API). That launch sends the test report. Reports show up in Firebase console → `jawroam-5a426` → Crashlytics, usually within a few minutes. The first report from a new app can take longer.

## Release signing (Android)

Release builds are signed with the upload keystore named in `android/key.properties`. That file and the keystore are never committed (`.gitignore` covers `key.properties`, `*.jks` and `*.keystore`). Without the file, `flutter build appbundle --release` still works but signs with the **debug** key and prints a warning; Play refuses such a bundle.

`android/key.properties`:

```properties
storeFile=/absolute/path/outside/the/repo/jawroam-upload.jks
storePassword=…
keyAlias=upload
keyPassword=…
```

`storeFile` should be an absolute path; a relative one is read from `android/app/`. A missing key fails the build with the key's name.

## Deep links (App Links, Universal Links)

`https://jawroam.com` and `https://www.jawroam.com` links to these paths open the app: `/{ar,en}/esim/…`, `/esim/…`, `/{ar,en}/countries/…`, `/{ar,en}/account/orders…` and `/{ar,en}/checkout/cliq/…`. `lib/app/deep_links.dart` maps them to screens (a country or region page through `GET /destinations/{slug}`, `?package=` preselected; an order to `/esims/{id}`; a CliQ checkout to `/checkout/pending/{id}`; sign-in first for order pages; anything else to the Store). The app keeps its own language, whatever the link's locale. `url` banners to a jawroam.com page the app has a screen for open that screen; other URLs open in the browser.

Verification needs the website to serve:

- `/.well-known/assetlinks.json`, for `com.jawroam.app`, with the SHA-256 fingerprints of the upload key and of Play's app signing key (Play Console → App integrity).
- `/.well-known/apple-app-site-association`, for `<TEAM_ID>.com.jawroam.app` (the Team ID is still a TODO in `ios/Runner/Runner.entitlements`).

Try a link on a device: `adb shell am start -a android.intent.action.VIEW -d "https://jawroam.com/en/esim/turkey?package=303"`; `adb shell pm get-app-links com.jawroam.app` shows whether the domains verified.

## Tests and checks

```sh
flutter analyze
flutter test
```

Tests always run against the mock (no defines are passed).

## App icons and native splash

The brand logos are the SVGs in `assets/brand/` (see `lib/core/brand/brand_assets.dart`): `logo.svg` on light backgrounds, `mobile-splash-02.svg` (the same in white) on navy, and `mobile-splash-01.svg` (the symbol alone) where only the symbol fits. They give their colours as `fill` attributes, because flutter_svg ignores `<style>` and would draw class-styled shapes black. If a designer exports them again with CSS classes, inline the fills (`test/core/brand/brand_assets_test.dart` fails until you do).

The PNGs in `assets/icon/` (including the Android 13+ themed icon layer, `app_icon_monochrome.png`) and the notification icon (`android/app/src/main/res/drawable-*/ic_stat_notification.png`) are drawn from the symbol by a script. It needs ImageMagick 7 (`magick`; its built-in SVG renderer is enough) and Pillow:

```sh
python3 tool/gen_brand_images.py
```

The launcher icons and the native splash are then generated from `assets/icon/` into `android/` and `ios/`, and the generated files are committed. The settings are in `flutter_launcher_icons.yaml` and `flutter_native_splash.yaml`. The native splash shows the symbol at 120 dp in the middle of the screen, and Splash (00) starts from the same place: keep `SPLASH_SYMBOL_DP` in the script and `_Splash.nativeSymbolSize` in `splash_screen.dart` equal.

The two generators aren't dependencies of the app: the current `flutter_launcher_icons` can't resolve next to `flutter_svg` (they need different versions of `cli_util`). To regenerate, run them from a separate package:

```sh
mkdir -p /tmp/icon_tools && cat > /tmp/icon_tools/pubspec.yaml <<'EOF'
name: icon_tools
publish_to: none
environment:
  sdk: ^3.8.0
dependencies:
  flutter:
    sdk: flutter
  flutter_launcher_icons: ^0.14.4
  flutter_native_splash: ^2.4.6
EOF
(cd /tmp/icon_tools && flutter pub get)
P=/tmp/icon_tools/.dart_tool/package_config.json
dart --packages=$P ~/.pub-cache/hosted/pub.dev/flutter_launcher_icons-0.14.4/bin/flutter_launcher_icons.dart -f flutter_launcher_icons.yaml
dart --packages=$P ~/.pub-cache/hosted/pub.dev/flutter_native_splash-<version>/bin/create.dart --path=flutter_native_splash.yaml
```

Run the `dart` lines from the repo root. Replace `<version>` with the version that `pub get` resolved.

After regenerating, check `git diff`:

- In `ios/Runner.xcodeproj/project.pbxproj`, `ASSETCATALOG_COMPILER_GENERATE_SWIFT_ASSET_SYMBOL_EXTENSIONS` must stay `YES` (the icon tool sets it to `AppIcon`, a bug).
- `ios/Runner/Info.plist` only gets reformatted and given `UIStatusBarHidden = false` (the default), so you can restore it.
- `ios/Runner/Base.lproj/LaunchScreen.storyboard` declares the image as 480×480 (the source's pixels). That's expected: the image view centres the image at its own point size, 120 pt.

## Notes

- Android builds need a full JDK 17. If the default Java on your machine can't compile (for example a JDK 25 runtime without `javac`), point Flutter at JDK 17: `flutter config --jdk-dir=<path to JDK 17>`.
- iOS builds need a Mac with Xcode.
