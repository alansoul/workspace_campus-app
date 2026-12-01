# Security Policy (`campus_mobile`)

Report security issues privately via GitHub Security Advisories on `alansoul/workspace_campus-app`. Do not disclose vulnerabilities in public issues.

## Client Security Controls

- **Encrypted Credential Storage:** Refresh and access tokens are persisted in hardware-backed storage via `FlutterSecureStorage` (`encryptedSharedPreferences: true` on Android, Keychain on iOS/macOS, Credential Manager on Windows).
- **HTTPS Enforcement:** `ApiEndpoints.isSecureEndpoint()` rejects non-TLS endpoints outside local loopback development (`localhost`, `127.0.0.1`, `10.0.2.2`).
- **Privacy-Preserving Crash Telemetry:** `SentryFlutter` initializes with `sendDefaultPii = false` in `lib/main.dart`.
- **Single-Flight Token Refresh:** `AuthInterceptor` serializes queued `401` refresh requests safely to prevent credential race conditions.
