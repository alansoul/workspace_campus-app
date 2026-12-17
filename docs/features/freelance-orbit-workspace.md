# Freelance Orbit Workspace & Lifecycle Polling (`campus_mobile`)

Architectural notes for the multi-role freelance marketplace and escrow screen across Android mobile and Windows desktop viewports.

## Key Design Patterns

- **Responsive Entry Widget (`CampusFreelanceScreen`)**:
  - Implemented in `lib/features/freelance/presentation/screens/campus_freelance_screen.dart` as a Riverpod `ConsumerStatefulWidget` with `WidgetsBindingObserver`.
  - Switches seamlessly between a mobile stacked shell (`< 900px`) with bottom sheets (`NorthstarModalCard`) and a persistent desktop navigation + split-pane workspace (`>= 900px`).
- **Workspace Role Tab Mapping**:
  - Reads `freelanceServiceProvider`'s `activeWorkspaceMode` during `initState()` to land users directly in their active context:
    - `FREELANCER` -> tab `0`
    - `CLIENT` -> tab `4`
    - `AGENCY` -> tab `6`
    - `ADMIN` -> tab `8`
- **Bandwidth-Safe Lifecycle Polling**:
  - Uses `_isForeground` updated in `didChangeAppLifecycleState(AppLifecycleState state)` so backgrounded mobile/desktop windows pause periodic fetches automatically.
  - Runs `_autoRefreshTimer` on a `60`-second foreground interval (`_isTestBinding()` guards widget tests against pending timer assertions), while triggering an immediate `refreshSilently()` upon returning to `AppLifecycleState.resumed`.
