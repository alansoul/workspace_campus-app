import 'dart:async';
import 'package:dio/dio.dart';
import 'package:sentry_flutter/sentry_flutter.dart';
import '../constants/api_endpoints.dart';
import '../storage/secure_storage_service.dart';

class AuthInterceptor extends QueuedInterceptor {
  final SecureStorageService _storage;
  final Dio _dio;
  late final Dio _refreshDio;

  AuthInterceptor(this._storage, this._dio) {
    // Dedicated bare Dio instance without AuthInterceptor so token refresh
    // NEVER deadlocks QueuedInterceptor or recurses into infinite 401 loops.
    _refreshDio = Dio(
      BaseOptions(
        baseUrl: _dio.options.baseUrl,
        connectTimeout: const Duration(seconds: 25),
        receiveTimeout: const Duration(seconds: 25),
        contentType: 'application/json',
        responseType: ResponseType.json,
      ),
    );
  }

  Future<String?> _persistCookiesFromHeaders(List<String>? setCookie) async {
    if (setCookie == null) return null;
    String? newAccess;
    String? newRefresh;
    for (final cookie in setCookie) {
      if (cookie.startsWith('token=')) {
        final token = cookie.split(';').first.split('=').last;
        if (token.isNotEmpty) newAccess = token;
      } else if (cookie.startsWith('refresh_token=')) {
        final refresh = cookie.split(';').first.split('=').last;
        if (refresh.isNotEmpty) newRefresh = refresh;
      }
    }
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

  @override
  Future<void> onRequest(RequestOptions options, RequestInterceptorHandler handler) async {
    final token = await _storage.getAccessToken();
    if (token != null && token.isNotEmpty) {
      options.headers['Authorization'] = 'Bearer $token';
    }
    options.headers['Accept'] = 'application/json';
    return handler.next(options);
  }

  @override
  Future<void> onResponse(Response response, ResponseInterceptorHandler handler) async {
    await _persistCookiesFromHeaders(response.headers['set-cookie']);
    return handler.next(response);
  }

  @override
  Future<void> onError(DioException err, ErrorInterceptorHandler handler) async {
    final alreadyRetried = err.requestOptions.extra['_authRetried'] == true;
    if (err.response?.statusCode == 401 &&
        !alreadyRetried &&
        !err.requestOptions.path.contains(ApiEndpoints.login) &&
        !err.requestOptions.path.contains(ApiEndpoints.refresh)) {
      final refreshToken = await _storage.getRefreshToken();
      if (refreshToken != null && refreshToken.isNotEmpty) {
        try {
          final refreshResponse = await _refreshDio.post<dynamic>(
            ApiEndpoints.refresh,
            options: Options(headers: {'x-refresh-token': refreshToken}),
          );

          if (refreshResponse.statusCode == 200) {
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
              final retryOptions = err.requestOptions;
              retryOptions.extra['_authRetried'] = true;
              retryOptions.headers['Authorization'] = 'Bearer $newAccessToken';
              final response = await _refreshDio.fetch<dynamic>(retryOptions);
              return handler.resolve(response);
            }
          }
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
