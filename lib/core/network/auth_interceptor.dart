import 'dart:async';
import 'package:dio/dio.dart';
import 'package:sentry_flutter/sentry_flutter.dart';
import '../constants/api_endpoints.dart';
import '../storage/secure_storage_service.dart';

class AuthInterceptor extends QueuedInterceptor {
  final SecureStorageService _storage;
  final Dio _dio;

  AuthInterceptor(this._storage, this._dio);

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
    final setCookie = response.headers['set-cookie'];
    if (setCookie != null) {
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
          await _storage.saveTokens(accessToken: existingAccess, refreshToken: newRefresh);
        }
      }
    }
    return handler.next(response);
  }

  @override
  Future<void> onError(DioException err, ErrorInterceptorHandler handler) async {
    if (err.response?.statusCode == 401 &&
        !err.requestOptions.path.contains(ApiEndpoints.login) &&
        !err.requestOptions.path.contains(ApiEndpoints.refresh)) {
      final refreshToken = await _storage.getRefreshToken();
      if (refreshToken != null && refreshToken.isNotEmpty) {
        try {
          final refreshResponse = await _dio.post(
            ApiEndpoints.refresh,
            options: Options(headers: {'x-refresh-token': refreshToken}),
          );

          if (refreshResponse.statusCode == 200) {
            final bodyToken = refreshResponse.data is Map
                ? (refreshResponse.data as Map)['accessToken']
                : null;
            final newAccessToken =
                (bodyToken is String && bodyToken.isNotEmpty)
                    ? bodyToken
                    : await _storage.getAccessToken();
            if (newAccessToken != null && newAccessToken.isNotEmpty) {
              await _storage.saveTokens(accessToken: newAccessToken);
              final retryOptions = err.requestOptions;
              retryOptions.headers['Authorization'] = 'Bearer $newAccessToken';
              final response = await _dio.fetch(retryOptions);
              return handler.resolve(response);
            }
          }
        } catch (_) {
          await _storage.clearAll();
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