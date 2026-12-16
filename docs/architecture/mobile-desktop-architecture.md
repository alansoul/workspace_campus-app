# Mobile & Desktop Architecture (`campus_mobile`)

Unified Flutter client (`sdk: ^3.13.7`) targeting **Android `.apk`**, **Windows Desktop `.exe`**, and **Flutter Web** with `flutter_riverpod`, `dio`, `flutter_secure_storage`, `socket_io_client`, `livekit_client`, `app_links`, and `webview_flutter`.

- **All Mermaid Sources (`docs/diagrams/`):**
  - Flutter & System: [campus-mobile-architecture.mmd](../diagrams/campus-mobile-architecture.mmd), [polyrepo-topology.mmd](../diagrams/polyrepo-topology.mmd), [system-architecture.mmd](../diagrams/system-architecture.mmd), [deployment-and-ci.mmd](../diagrams/deployment-and-ci.mmd)
  - Auth & Google Cloud: [auth-architecture.mmd](../diagrams/auth-architecture.mmd), [auth-sequence.mmd](../diagrams/auth-sequence.mmd), [google-cloud-integrations.mmd](../diagrams/google-cloud-integrations.mmd) · Guide: [auth-and-google-cloud.md](auth-and-google-cloud.md)
  - Feature Pipelines: [academics-sync-pipeline.mmd](../diagrams/academics-sync-pipeline.mmd), [realtime-chat-livekit.mmd](../diagrams/realtime-chat-livekit.mmd), [northstar-workflow-architecture.mmd](../diagrams/northstar-workflow-architecture.mmd), [freelance-escrow-flow.mmd](../diagrams/freelance-escrow-flow.mmd), [finance-ledger-and-payouts.mmd](../diagrams/finance-ledger-and-payouts.mmd), [ai-copilot-flow.mmd](../diagrams/ai-copilot-flow.mmd), [storage-and-caching-pipeline.mmd](../diagrams/storage-and-caching-pipeline.mmd)

---

## 1. Dual Responsive Shell & Breakpoints

- **`DashboardShell` (`width >= 900px`):**
  - **Mobile (`< 900px`):** `MobilePastelHome` (mode pill strip, `RadialProgressRing`, `HatchedBarChart`, 2x2 Bento tiles, filterable `CapsuleCard` launchers), `FloatingPastelDock` with center `+` hub, and right-edge `EdgeSwitcherOverlay`.
  - **Desktop (`>= 900px`):** `DesktopBentoDashboard` with collapsible left rail (`76px`/`244px`), Workspace Mode 2x2 switcher (`FREELANCER`, `CLIENT`, `AGENCY`, `ADMIN`), 4-column KPI strip, and `AppBar` quick toggles.
- **Feature Responsive Breakpoints:**
  - `CampusAcademicsScreen` (`>= 900px`): 264px left sidebar rail vs mobile horizontal pills + `All Hub` sheet.
  - `CampusFreelanceScreen` (`>= 900px`): persistent 268px sidebar + 40/60 contract split-pane vs mobile `Drawer` + `DraggableScrollableSheet`.
  - `CampusChatScreen` (`>= 900px`): wide multi-pane Circle layout + `AdaptiveCallOverlay` / `FloatingCallDock`.
  - `AdminConsoleView` (`>= 980px`): 248px `NORTHSTAR CONTROL` left rail vs horizontal pills.

---

## 2. State, Networking, Auth & Platform Bridges

| Layer | Implementation | Details |
| :--- | :--- | :--- |
| **Bootstrap & Theme** | `lib/main.dart`, `app_theme.dart` | `ProviderScope`, optional `SentryFlutter` (`sendDefaultPii = false`), Light Pastel / Dark Obsidian (`5` accents) persisted in `SharedPreferences` |
| **HTTP & Token Refresh** | `api_client.dart`, `auth_interceptor.dart` | `Dio` (`60s` timeout) with `QueuedInterceptor` using an isolated `_refreshDio` (`25s`) + `x-refresh-token` header + `set-cookie` capture; preserves tokens across `502`/timeouts |
| **Hardware Keystore** | `secure_storage_service.dart` | `FlutterSecureStorage` (`AndroidOptions(encryptedSharedPreferences: true)`, iOS Keychain `first_unlock`) |
| **Native Proof-of-Work OTP** | `auth_api_service.dart` | Solves `SHA-256` prefix `000` challenges from `/auth/otp/challenge` before requesting OTPs without a browser Turnstile widget |
| **Google OAuth2 (Native)** | `google_oauth_service.dart`, `MainActivity.kt` | Android/iOS external browser -> `northstar://auth/callback` (`AppLinks`); Windows desktop ephemeral `HttpServer` loopback `http://127.0.0.1:<port>/callback` |
| **File Pickers, GPS & Downloads** | `device_file_picker_helper_io.dart`, `device_location_helper_io.dart`, `external_url_helper.dart` | Android `MethodChannel` (`ACTION_OPEN_DOCUMENT` `<=25MB`, `LocationManager` GPS); Windows PowerShell (`OpenFileDialog` `<=50MB`, `GeoCoordinateWatcher`); authenticated `Dio` download + `/api/chat/proxy-file` rewrite |
| **3D Mochi / Atlas AI** | `atlas_avatar_widget.dart`, `mochi_avatar_widget.dart` | Android/iOS render live Three.js via `webview_flutter` (`/mochi-embed`) bridged via `window.setMochiConfig` / `window.setMochiState`; Desktop/Web/error falls back cleanly to custom Flutter painter |

---

## 3. Architecture Diagram

```mermaid
flowchart TB
  subgraph Boot["App Bootstrap (lib/main.dart)"]
    Main["main() -> SentryFlutter (optional) + ProviderScope\nCampusWorkspaceApp watches authControllerProvider & appThemeProvider"]
    Theme["AppThemeNotifier (SharedPreferences)\nLight Pastel Cream vs Dark Obsidian + 5 Accents"]
    Login["LoginScreen (>=900px Desktop Showcase | Mobile Card)\nDomain Check, Native SHA-256 PoW OTP, Password, Google OAuth"]
    Shell["DashboardShell (Breakpoint: width >= 900)"]
  end

  subgraph ResponsiveUI["Adaptive Layout Shells"]
    Desktop["Desktop Bento (width >= 900px)\nCollapsible Sidebar + 4 KPIs + Workspace Mode Grid + AppBar Toggles"]
    Mobile["Mobile Pastel Home (width < 900px)\nMode Pills, Radial Ring, Hatched Pulse Chart, FloatingPastelDock, EdgeSwitcherOverlay"]
  end

  subgraph Modules["Feature Capsules (lib/features/*)"]
    Acad["academics/\nTimetable, 75% Attendance, Drive, Gmail/Drive Sync, 10-Section Profile + DP/Banner"]
    Chat["chat/\nCircle Conversations, Communities, Polls, UPI, 24h Status\nAdaptiveCallOverlay + Multi-Call Hold + ScreenShare Spotlight"]
    Free["freelance/\nCampusFreelanceScreen (Desktop 40/60 Split vs Mobile BottomSheet)\nContractRoom, 3-Tier Services, Custom Offers, Agency Splits, Sandbox Checkout"]
    Admin["admin/\nAdminConsoleView (>=980px Rail)\nOverview, Health, Student ID Verify, Marketplace KYC & Disputes"]
    Copilot["copilot/ & settings/\nAtlasCopilotScreen, MochiCopilotSheet, 56 Acts, WebView 3D + Painter Fallback\nAccountLinkingCard (Campus + Multi-Gmail)"]
  end

  subgraph DataLayer["Networking & Persistence (lib/core/*)"]
    Dio["apiClientProvider (Dio 60s timeout) + AuthInterceptor (QueuedInterceptor)\nSeparate _refreshDio prevents 401 deadlock; captures set-cookie"]
    SecStore["SecureStorageService\nAndroid EncryptedSharedPreferences & iOS Keychain"]
    SockMob["ChatService (socket_io_client) + livekit_client (Adaptive Profiles)"]
  end

  subgraph NativeBridges["Platform-Specific Bridges"]
    Android["Android (MainActivity.kt + AndroidManifest)\nnorthstar://auth/callback (AppLinks)\nMethodChannels: files (ACTION_OPEN_DOCUMENT 25MB), location (GPS)"]
    Windows["Windows Desktop (runner/main.cpp + Dart IO)\nLoopback HttpServer (127.0.0.1 OAuth)\nPowerShell OpenFileDialog (50MB) + GeoCoordinateWatcher + Downloads"]
  end

  Main --> Theme --> Shell
  Main --> Login
  Shell --> Desktop
  Shell --> Mobile
  Desktop --> Modules
  Mobile --> Modules
  Modules --> Dio --> SecStore
  Modules --> SockMob
  Modules --> NativeBridges
```
