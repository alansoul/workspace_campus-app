# Campus Mobile & Desktop (`campus_mobile`)

**Cross-platform Flutter client for Northstar Campus — serving global universities and students on Android (`.apk`), Windows Desktop (`.exe`), iOS, and Web from a unified Dart/Riverpod codebase.**

---

## Key Features & Adaptive UI

| Feature Area | Description | Adaptive Presentation |
| :--- | :--- | :--- |
| **Multi-Tenant Authentication** | Institutional email domain resolution, OTP login/registration, Google OAuth, password recovery, and campus linking | Glassmorphic fluid backdrop, 6-digit OTP autofill boxes, hardware keystore persistence (`FlutterSecureStorage`) |
| **Mobile Pastel Studio Bento (`< 900px`)** | Progress ring hero (`RadialProgressRing`), Mochi card, diagonal-hatched weekly activity chart (`HatchedBarChart`), `2x2` `PastelBentoTile` launchpad, and `FloatingPastelDock` | Touch-ergonomic cards, bottom quick-create sheet (`+`), safe-area bottom insets |
| **Desktop Bento Workspace (`>= 900px`)** | Full-width rail + workspace Bento grid, live question activity pulse, customizable Light/Dark Obsidian Moon theme (`appThemeProvider`) | Keyboard navigation, wide-screen grid cards, quick-jump drawers |
| **University Academics Hub** | Attendance `75%` recovery calculator, timetables, tasks, assignments, exams, practicals, lecture drive notes, Q&A forum, events + RSVPs, faculty directory, lost & found, grievances, Gmail circular sync | Tabbed hub with native dialogs wired to live PostgreSQL CRUD endpoints |
| **Freelance & Escrow Marketplace** | Campus project listings, peer proposal bidding, transactional contract award, and client-authorized escrow release ledger (`WaveSparkline` summary) | Real-time status pills and contract milestone sheets |
| **Real-Time Chat & Calls** | Socket.IO workspace channels, direct messaging, file sharing, presence indicators, and LiveKit WebRTC call rooms | Adaptive Light/Dark chat bubbles and call sheets |
| **Mochi AI Copilot & Studio** | Native interactive `MochiAvatarWidget` with coat customization (`mochi_settings.dart`), live activity tracking, and BYOK/system copilot sheet | Animated canvas companion with Dark/Light contrast adaptation |
| **Institution Admin Console** | Live tenant overview KPIs, user account status moderation (`ACTIVE`/`SUSPENDED`), and grievance workflow triage | Dedicated `AdminConsoleView` gated to institutional admins |

---

## Architecture Overview

Source: [campus-mobile-architecture.mmd](docs/diagrams/campus-mobile-architecture.mmd)

```mermaid
flowchart TB
  Boot["main.dart<br/>ProviderScope + SentryFlutter + Light/Dark Themes"]
  AuthCtrl["AuthController -> LoginScreen | DashboardShell"]

  subgraph Core["lib/core/ & lib/shared/"]
    API["network/api_client.dart + AuthInterceptor (401 Refresh)"]
    Storage["storage/secure_storage_service.dart (Keystore / Keychain)"]
    Theme["theme/app_theme.dart + constants/app_colors.dart"]
    Pastel["shared/widgets/pastel_bento_widgets.dart"]
  end

  subgraph Shell["Adaptive DashboardShell (900px Breakpoint)"]
    Desktop["Desktop Bento Dashboard (>= 900px)"]
    Mobile["Mobile Pastel Studio Home (< 900px)"]
  end

  subgraph Modules["Implemented Features (lib/features/*)"]
    Acad["academics/"]
    Admin["admin/"]
    Chat["chat/"]
    Copilot["copilot/ & settings/"]
    Freelance["freelance/"]
  end

  Boot --> AuthCtrl --> Shell --> Modules
  Modules --> Core
```

---

## Local Development Setup

### Prerequisites
- Flutter SDK `^3.13.7` (with Dart SDK)
- Visual Studio C++ workload (Windows Desktop builds) or Android SDK/Emulator
- Optional: local `campus-api` running on port `4000` (otherwise defaults to `https://workspace-campus-api-s0d3.onrender.com/api`)

### Run Locally

```powershell
cd campus_mobile
flutter pub get

# Windows Desktop connecting to local campus-api
flutter run -d windows --dart-define=API_URL=http://localhost:4000/api

# Android Emulator connecting to host machine localhost:4000
flutter run -d android --dart-define=API_URL=http://10.0.2.2:4000/api

# Browser Live Preview
flutter run -d web-server --web-hostname 0.0.0.0 --web-port 8080 --dart-define=API_URL=http://localhost:4000/api
```

*Security Note:* `ApiEndpoints.isSecureEndpoint()` requires `https://` for all remote hosts and restricts cleartext `http://` to `localhost`, `127.0.0.1`, and `10.0.2.2`. Pass `--dart-define=SENTRY_DSN=...` for optional release crash telemetry (`sendDefaultPii = false`).

---

## Testing & Release Builds

```powershell
dart format --output=none --set-exit-if-changed lib test
flutter analyze --no-fatal-infos
flutter test

# Build release artifacts
flutter build apk --release        # build/app/outputs/flutter-apk/app-release.apk
flutter build windows --release    # build/windows/x64/runner/Release/campus_mobile.exe
```

*(Note: Distribute the entire `Release/` folder for Windows, as `campus_mobile.exe` requires its sibling DLLs and `data/` directory.)*

---

## Documentation Hub

- **[Mobile & Desktop Architecture](docs/architecture/mobile-desktop-architecture.md)**
- **[Local Setup Guide](docs/dev/local-setup.md)**
- **[Testing & CI Guide](docs/dev/testing-guide.md)**
- **[Architecture Decision Records](docs/adr/README.md)**
- **[Project Structure Reference](docs/project-structure.md)** · **[File Map](FILE_MAP.md)**
- **[Contributing](CONTRIBUTING.md)** · **[Security Policy](SECURITY.md)**
