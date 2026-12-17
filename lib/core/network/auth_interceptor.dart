// ============================================================================
// auth_interceptor.dart
// Purpose: Dio `QueuedInterceptor` that attaches Bearer tokens, syncs rotated
//          auth cookies, refreshes expired JWTs on 401, and reports 5xx/timeouts.
// Role in app: Attached to `apiClientProvider` in `api_client.dart` and backed
//              by `SecureStorageService` for persisted credentials.
// ============================================================================

import 'dart:async';
import 'package:dio/dio.dart';
import 'package:sentry_flutter/sentry_flutter.dart';
import '../constants/api_endpoints.dart';
import '../storage/secure_storage_service.dart';

/// Intercepts all outgoing HTTP requests and incoming responses/errors.
///
/// Extends `QueuedInterceptor` so simultaneous 401 failures queue up cleanly
/// instead of triggering racing token-refresh calls.
class AuthInterceptor extends QueuedInterceptor {
  final SecureStorageService _storage;
  final Dio _dio;
  late final Dio _refreshDio;

  /// Creates the interceptor with `_storage` for token persistence and `_dio`
  /// for base URL inheritance on the internal refresh client.
  AuthInterceptor(this._storage, this._dio) {
    // Dedicated bare Dio instance without AuthInterceptor so token refresh
    // NEVER deadlocks QueuedInterceptor or recurses into infinite 401 loops.
    // Use a 60s timeout so Render cold starts or slow cellular networks don't trigger early logouts.
    _refreshDio = Dio(
      BaseOptions(
        baseUrl: _dio.options.baseUrl,
        connectTimeout: const Duration(seconds: 60),
        receiveTimeout: const Duration(seconds: 60),
        contentType: 'application/json',
        responseType: ResponseType.json,
      ),
    );
  }

  /// Extracts `token` and `refresh_token` cookies from `setCookie` response headers
  /// and saves any rotated credentials into `_storage`.
  Future<String?> _persistCookiesFromHeaders(List<String>? setCookie) async {
    if (setCookie == null) return null;
    String? newAccess;
    String? newRefresh;
    // Scan each `Set-Cookie` header value before the first `;` attribute delimiter.
    for (final cookie in setCookie) {
      if (cookie.startsWith('token=')) {
        final token = cookie.split(';').first.split('=').last;
        if (token.isNotEmpty) newAccess = token;
      } else if (cookie.startsWith('refresh_token=')) {
        final refresh = cookie.split(';').first.split('=').last;
        if (refresh.isNotEmpty) newRefresh = refresh;
      }
    }
    // Persist new access token (and optional refresh token), or keep existing access
    // token when only the refresh cookie rotated.
    if (newAccess != null) {
      await _storage.saveTokens(accessToken: newAccess, refreshToken: newRefresh);
    } else if (newRefresh != null) {
      final existingAccess = await _storage.getAccessToken();
      if (existingAccess != null && existingAccess.isNotEmpty) {
        await _storage.saveTokens(
          accessToken: existingAccess,
          refreshToken: newRefresh,
        );
      }
    }
    return newAccess;
  }

  /// Injects the stored `Bearer` token and JSON `Accept` header on every request.
  @override
  Future<void> onRequest(RequestOptions options, RequestInterceptorHandler handler) async {
    final token = await _storage.getAccessToken();
    if (token != null && token.isNotEmpty) {
      options.headers['Authorization'] = 'Bearer $token';
    }
    options.headers['Accept'] = 'application/json';
    return handler.next(options);
  }

  /// Captures any rotated auth cookies returned by successful responses.
  @override
  Future<void> onResponse(Response response, ResponseInterceptorHandler handler) async {
    await _persistCookiesFromHeaders(response.headers['set-cookie']);
    return handler.next(response);
  }

  /// Attempts one transparent token refresh on 401 responses, replays the
  /// failed request, clears tokens on explicit 401/403 refresh rejection, and
  /// forwards 5xx/timeout errors to Sentry.
  @override
  Future<void> onError(DioException err, ErrorInterceptorHandler handler) async {
    // Guard with `_authRetried` so each failed request retries at most once,
    // and never intercept the login or refresh endpoints themselves.
    final alreadyRetried = err.requestOptions.extra['_authRetried'] == true;
    if (err.response?.statusCode == 401 &&
        !alreadyRetried &&
        !err.requestOptions.path.contains(ApiEndpoints.login) &&
        !err.requestOptions.path.contains(ApiEndpoints.refresh)) {
      final refreshToken = await _storage.getRefreshToken();
      if (refreshToken != null && refreshToken.isNotEmpty) {
        try {
          // Request a fresh access token via the isolated `_refreshDio` client.
          final refreshResponse = await _refreshDio.post<dynamic>(
            ApiEndpoints.refresh,
            options: Options(headers: {'x-refresh-token': refreshToken}),
          );

          if (refreshResponse.statusCode == 200) {
            // Prefer explicit JSON body tokens, falling back to Set-Cookie or storage.
            final cookieAccess = await _persistCookiesFromHeaders(
              refreshResponse.headers['set-cookie'],
            );
            final bodyMap = refreshResponse.data is Map
                ? (refreshResponse.data as Map)
                : null;
            final bodyToken = bodyMap?['accessToken'] ?? bodyMap?['token'];
            final bodyRefresh = bodyMap?['refreshToken'];
            final newAccessToken =
                (bodyToken is String && bodyToken.isNotEmpty)
                    ? bodyToken
                    : (cookieAccess ?? await _storage.getAccessToken());
            if (newAccessToken != null && newAccessToken.isNotEmpty) {
              await _storage.saveTokens(
                accessToken: newAccessToken,
                refreshToken: bodyRefresh is String && bodyRefresh.isNotEmpty
                    ? bodyRefresh
                    : null,
              );
              // Replay the original request once with the newly issued token.
              final retryOptions = err.requestOptions;
              retryOptions.extra['_authRetried'] = true;
              retryOptions.headers['Authorization'] = 'Bearer $newAccessToken';
              final response = await _refreshDio.fetch<dynamic>(retryOptions);
              return handler.resolve(response);
            }
          }
          // Non-200 auth rejections mean the refresh token is revoked/expired.
          if (refreshResponse.statusCode == 401 ||
              refreshResponse.statusCode == 403) {
            await _storage.clearAll();
          }
        } on DioException catch (refreshErr) {
          final code = refreshErr.response?.statusCode;
          // Only wipe local tokens on explicit 401/403; never log out on 502/timeout.
          if (code == 401 || code == 403) {
            await _storage.clearAll();
          }
        } catch (_) {
          // Preserve tokens on non-auth errors
        }
      }
    }
    // Report backend 5xx failures and network timeouts to Sentry without blocking error propagation.
    final status = err.response?.statusCode ?? 0;
    final isTimeout = err.type == DioExceptionType.connectionTimeout ||
        err.type == DioExceptionType.receiveTimeout;
    if ((status >= 500 || isTimeout) && Sentry.isEnabled) {
      unawaited(
        Sentry.captureException(
          err,
          stackTrace: err.stackTrace,
          withScope: (scope) {
            scope.setTag('http.path', err.requestOptions.path);
            scope.setTag('http.method', err.requestOptions.method);
            scope.setTag('http.status_code', status.toString());
          },
        ),
      );
    }
    return handler.next(err);
  }
}
