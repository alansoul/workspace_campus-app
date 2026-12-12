# Local Setup Guide (`campus_mobile`)

Configure and run **Northstar Campus** locally on Windows Desktop, Android Emulator, iOS Simulator, or Web Preview.

---

## 1. Prerequisites

- **Flutter SDK:** `^3.13.7` (`flutter doctor -v` passing for your target platform)
- **Windows Desktop Target:** Visual Studio with Desktop C++ toolchain
- **Android Target:** Android SDK & AVD Emulator (or USB debugging device)

---

## 2. Backend Endpoint Configuration (`--dart-define`)

`ApiEndpoints.baseUrl` ([lib/core/constants/api_endpoints.dart](../../lib/core/constants/api_endpoints.dart)) defaults to the hosted production API (`https://workspace-campus-api-s0d3.onrender.com/api`).

Override `API_URL` at runtime to target a local `campus-api` server on port `4000`:

| Target Environment | Launch Command |
| :--- | :--- |
| **Windows Desktop** | `flutter run -d windows --dart-define=API_URL=http://localhost:4000/api` |
| **Android Emulator** | `flutter run -d android --dart-define=API_URL=http://10.0.2.2:4000/api` |
| **Browser Preview** | `flutter run -d web-server --web-hostname 0.0.0.0 --web-port 8080 --dart-define=API_URL=http://localhost:4000/api` |

Enable optional crash reporting in release builds via `--dart-define=SENTRY_DSN=<your_dsn>`.
