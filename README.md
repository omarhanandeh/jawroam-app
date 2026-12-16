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

## Notes

- Android builds need a full JDK 17. If the default Java on your machine can't compile (for example a JDK 25 runtime without `javac`), point Flutter at JDK 17: `flutter config --jdk-dir=<path to JDK 17>`.
- iOS builds need a Mac with Xcode.
