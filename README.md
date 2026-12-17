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

## Tests and checks

```sh
flutter analyze
flutter test
```

Tests always run against the mock (no defines are passed).

## App icons and native splash

The launcher icons and the native splash are generated from `assets/icon/` into `android/` and `ios/`, and the generated files are committed. The settings are in `flutter_launcher_icons.yaml` and `flutter_native_splash.yaml`.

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
- `ios/Runner/Assets.xcassets/LaunchImage.imageset/` must hold transparent 1×1 images. The splash tool writes opaque black pixels, which show as a dot in the middle of the splash.

## Notes

- Android builds need a full JDK 17. If the default Java on your machine can't compile (for example a JDK 25 runtime without `javac`), point Flutter at JDK 17: `flutter config --jdk-dir=<path to JDK 17>`.
- iOS builds need a Mac with Xcode.
