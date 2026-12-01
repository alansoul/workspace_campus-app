# Architecture Decision Records (`campus_mobile`)

Key client design and engineering decisions for `campus_mobile`.

- **ADR-001: Single Codebase for Mobile, Desktop & Web** — Consolidates Android, Windows Desktop, and Web live preview inside Flutter `^3.13.7` + Riverpod so API models, authentication interceptors, and academic business logic share one tested core.
- **ADR-002: Breakpoint Split at `900px` (Mobile Pastel Studio vs Desktop Bento)** — Renders thumb-ergonomic Bento widgets (`RadialProgressRing`, `HatchedBarChart`, `FloatingPastelDock`) below `900px` and rich multi-column Desktop workspace panels at `>= 900px`.
- **ADR-003: Queued Single-Flight Auth Interceptor & Encrypted Secure Storage** — Protects tokens with `FlutterSecureStorage` and prevents concurrent `401` refresh races via `QueuedInterceptor`.
- **ADR-004: Automated Structure Documentation Sync** — Uses `.github/workflows/sync-docs.yml` (`scripts/update_project_structure.mjs`) to regenerate `FILE_MAP.md` and `docs/project-structure.md` consistently on PRs.
