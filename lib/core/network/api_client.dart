// ============================================================================
// api_client.dart
// Purpose: Configures and exposes the shared `Dio` HTTP client via Riverpod.
// Role in app: Core networking entry point watched by feature services and
//              repositories; wires `ApiEndpoints.baseUrl` and `AuthInterceptor`.
// ============================================================================

import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../constants/api_endpoints.dart';
import '../storage/secure_storage_service.dart';
import 'auth_interceptor.dart';

/// Provides the app-wide `Dio` HTTP client preconfigured with base URL,
/// generous cold-start timeouts, JSON defaults, and automatic auth refresh.
final apiClientProvider = Provider<Dio>((ref) {
  // Watch secure storage so the interceptor can read/update persisted JWT tokens.
  final storage = ref.watch(secureStorageProvider);

  // Configure default transport options; 60s timeouts tolerate Render cold starts.
  final dio = Dio(
    BaseOptions(
      baseUrl: ApiEndpoints.baseUrl,
      connectTimeout: const Duration(seconds: 60),
      receiveTimeout: const Duration(seconds: 60),
      contentType: 'application/json',
      responseType: ResponseType.json,
    ),
  );

  // Attach the queued auth interceptor to inject Bearer tokens and handle 401 refresh.
  dio.interceptors.add(AuthInterceptor(storage, dio));
  return dio;
});