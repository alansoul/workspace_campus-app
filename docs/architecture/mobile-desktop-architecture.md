# Mobile & Desktop Architecture (`campus_mobile`)

Multi-target client architecture built with Flutter (`sdk: ^3.13.7`), `flutter_riverpod`, `dio`, `flutter_secure_storage`, `socket_io_client`, and `livekit_client`.

---

## 1. Dual Responsive Shell Strategy (`900px` Breakpoint)

`DashboardShell` evaluates screen width and adapts navigation, density, and visual hierarchy cleanly between handsets and desktop displays:

- **Mobile Pastel Studio Bento (`width < 900px`):** Implemented in `MobilePastelHome` and `PastelBentoWidgets` (`RadialProgressRing`, `HatchedBarChart`, `2x2` `PastelBentoTile` grid, `FloatingPastelDock` with center `+` action orb opening quick-create academic/gig workflows). Adapts cleanly between Light (Pastel Cream `#FBF9F6` / `#FAF8F5`) and Dark (`darkBackground` / elevated surfaces).
- **Desktop Bento Workspace (`width >= 900px`):** Preserves a multi-column workspace canvas paired with an interactive Mochi card, live workspace question categorization (`activityTrackerProvider`), and Light/Dark Obsidian theme switching (`appThemeProvider`).

---

## 2. State, Networking & Security Layers

| Layer | File | Responsibility |
| :--- | :--- | :--- |
| **Bootstrap & Theming** | `lib/main.dart`, `lib/core/theme/app_theme.dart`, `lib/core/constants/app_colors.dart` | `ProviderScope`, `Plus Jakarta Sans` typography, `ThemeMode` switching, optional `SentryFlutter` (`sendDefaultPii = false`) |
| **HTTP & Auth Interceptor** | `lib/core/network/api_client.dart`, `lib/core/network/auth_interceptor.dart` | Dio client with `QueuedInterceptor` handling Bearer token attachment, cookie capture, and serialized `401` refresh retries |
| **Secure Storage** | `lib/core/storage/secure_storage_service.dart` | Hardware-encrypted credential persistence across Android, iOS, and Windows |
| **Feature Controllers** | `academics_service.dart`, `admin_service.dart`, `auth_controller.dart`, `chat_service.dart`, `freelance_service.dart` | Isolated `ChangeNotifier` / `StateNotifier` stores consuming live `/api/*` REST endpoints |

---

## 3. Architecture Diagram

Source: [campus-mobile-architecture.mmd](../diagrams/campus-mobile-architecture.mmd)

```mermaid
flowchart TB
  Boot["main.dart<br/>ProviderScope + SentryFlutter + Adaptive Light/Dark Theme"]
  AuthCtrl["AuthController -> LoginScreen | DashboardShell"]

  subgraph Shell["Responsive DashboardShell (< 900px vs >= 900px)"]
    Mobile["MobilePastelHome<br/>Ring Hero + Pulse Chart + 2x2 Bento + FloatingPastelDock"]
    Desktop["Desktop Bento Workspace<br/>Side Rail + Mochi Card + Workspace Modules"]
  end

  subgraph Features["Implemented Features (lib/features/*)"]
    Acad["academics/"]
    Admin["admin/"]
    Chat["chat/"]
    Copilot["copilot/ & settings/"]
    Free["freelance/"]
  end

  Boot --> AuthCtrl --> Shell --> Features
```
