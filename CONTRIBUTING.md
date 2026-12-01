# Contributing to Campus Mobile & Desktop (`workspace_campus-app`)

1. Branch from `main` using `feat/*`, `fix/*`, or `docs/*`.
2. Follow feature-first module layout under `lib/features/<feature>/{data,presentation}/`.
3. Never commit `FILE_MAP.md` or `docs/project-structure.md` edits manually; `.github/workflows/sync-docs.yml` synchronizes them automatically on pull requests.
4. Run formatting, static analysis, and all Flutter unit/widget tests before opening a PR:

```powershell
dart format --output=none --set-exit-if-changed lib test
flutter analyze --no-fatal-infos
flutter test
```
