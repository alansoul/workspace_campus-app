# Authentication & Session Resilience (`campus_mobile`)

Overview of how the Flutter mobile and Windows desktop client maintains persistent authenticated sessions across restarts, network transitions, and Render cold starts.

## Core Components

- **`AuthInterceptor`** (`lib/core/network/auth_interceptor.dart`):
  - Extends Dio's `QueuedInterceptor` so concurrent `401 Unauthorized` responses serialize through a single refresh flow instead of firing competing token-rotation requests.
  - Uses a dedicated `_refreshDio` instance (without `AuthInterceptor` attached) to prevent recursive `401` interceptor loops.
  - Configured with a `60s` `connectTimeout` and `receiveTimeout` so slow mobile links or backend cold-start wakeups do not terminate valid refresh exchanges early.
- **Credential Synchronization**:
  - `_persistCookiesFromHeaders` parses rotated `token` and `refresh_token` `Set-Cookie` headers alongside JSON body tokens so mobile and desktop platforms store identical session credentials via `SecureStorageService`.
- **Token Persistence (`SecureStorageService`)**:
  - `lib/core/storage/secure_storage_service.dart` persists access/refresh tokens in OS secure storage (`Android Keystore` / `Windows Credential Vault`), preserving login state across app restarts.

## Client-Server Synergy

Paired with `AuthService.rotateRefreshToken` in `campus-api`, rotated refresh tokens remain redeemable inside the shared `20s` grace cache, preventing cascading multi-device logouts on flaky cellular networks.
