import 'dart:async';

import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../config/app_config.dart';
import '../demo/demo_backend_adapter.dart';
import '../storage/token_storage.dart';
import 'api_exception.dart';

/// Central HTTP client backed by [Dio] with JWT injection, single-flight 401
/// token refresh, and typed [ApiException] error mapping.
class ApiClient {
  ApiClient({
    required this._tokenStorage,
    String? baseUrl,
    this._onSessionExpired,
    Dio? dioOverride,
    Dio? rawDioOverride,
  }) : _baseUrl = baseUrl ?? AppConfig.apiBaseUrl {
    _dio = dioOverride ??
        Dio(
          BaseOptions(
            baseUrl: _baseUrl,
            connectTimeout: const Duration(seconds: 15),
            receiveTimeout: const Duration(seconds: 25),
            sendTimeout: const Duration(seconds: 30),
            headers: const <String, String>{
              'Accept': 'application/json',
            },
          ),
        );

    _rawDio = rawDioOverride ??
        Dio(
          BaseOptions(
            connectTimeout: const Duration(seconds: 15),
            receiveTimeout: const Duration(seconds: 30),
            sendTimeout: const Duration(seconds: 60),
          ),
        );

    _dio.interceptors.add(
      InterceptorsWrapper(
        onRequest: _handleRequest,
        onError: _handleError,
      ),
    );
  }

  final TokenStorage _tokenStorage;
  final String _baseUrl;
  VoidCallback? _onSessionExpired;
  late final Dio _dio;
  late final Dio _rawDio;
  Completer<bool>? _refreshCompleter;

  String get baseUrl => _baseUrl;

  /// Clean [Dio] instance without Authorization headers (for direct R2 PUTs).
  Dio get rawDio => _rawDio;

  set onSessionExpired(VoidCallback? callback) {
    _onSessionExpired = callback;
  }

  Future<void> _handleRequest(
    RequestOptions options,
    RequestInterceptorHandler handler,
  ) async {
    final skipAuth = options.extra['skipAuth'] == true;
    if (!skipAuth) {
      final token = await _tokenStorage.readAccessToken();
      if (token != null && token.isNotEmpty) {
        options.headers['Authorization'] = 'Bearer $token';
      }
    }
    handler.next(options);
  }

  Future<void> _handleError(
    DioException err,
    ErrorInterceptorHandler handler,
  ) async {
    final statusCode = err.response?.statusCode;
    final requestOptions = err.requestOptions;
    final isRetry = requestOptions.extra['_retried401'] == true;
    final skipAuth = requestOptions.extra['skipAuth'] == true;
    final isRefreshRoute = requestOptions.path.contains('/auth/refresh');

    if (statusCode == 401 && !isRetry && !skipAuth && !isRefreshRoute) {
      final refreshed = await _refreshTokensSingleFlight();
      if (refreshed) {
        try {
          final accessToken = await _tokenStorage.readAccessToken();
          requestOptions.extra['_retried401'] = true;
          if (accessToken != null && accessToken.isNotEmpty) {
            requestOptions.headers['Authorization'] = 'Bearer $accessToken';
          }
          final response = await _dio.fetch<dynamic>(requestOptions);
          handler.resolve(response);
          return;
        } on DioException catch (retryError) {
          handler.next(retryError);
          return;
        }
      } else {
        await _tokenStorage.clearTokens();
        _onSessionExpired?.call();
      }
    }

    handler.next(err);
  }

  Future<bool> _refreshTokensSingleFlight() async {
    final active = _refreshCompleter;
    if (active != null) {
      return active.future;
    }

    final completer = Completer<bool>();
    _refreshCompleter = completer;

    try {
      final refreshToken = await _tokenStorage.readRefreshToken();
      if (refreshToken == null || refreshToken.isEmpty) {
        completer.complete(false);
        return false;
      }

      final response = await _rawDio.post<Map<String, dynamic>>(
        '$_baseUrl/auth/refresh',
        data: <String, dynamic>{'refresh_token': refreshToken},
        options: Options(
          headers: const <String, String>{
            'Content-Type': 'application/json',
            'Accept': 'application/json',
          },
        ),
      );

      final data = response.data;
      final newAccess = data?['access_token'] as String?;
      final newRefresh = data?['refresh_token'] as String?;
      if (newAccess == null ||
          newAccess.isEmpty ||
          newRefresh == null ||
          newRefresh.isEmpty) {
        completer.complete(false);
        return false;
      }

      await _tokenStorage.saveTokens(
        AuthTokens(accessToken: newAccess, refreshToken: newRefresh),
      );
      completer.complete(true);
      return true;
    } catch (_) {
      completer.complete(false);
      return false;
    } finally {
      _refreshCompleter = null;
    }
  }

  Future<Map<String, dynamic>> getJson(
    String path, {
    Map<String, dynamic>? queryParameters,
    bool skipAuth = false,
  }) async {
    return _send(() => _dio.get<dynamic>(
          path,
          queryParameters: queryParameters,
          options: Options(extra: <String, dynamic>{'skipAuth': skipAuth}),
        ));
  }

  Future<Map<String, dynamic>> postJson(
    String path, {
    Map<String, dynamic>? data,
    Map<String, dynamic>? queryParameters,
    bool skipAuth = false,
  }) async {
    return _send(() => _dio.post<dynamic>(
          path,
          data: data,
          queryParameters: queryParameters,
          options: Options(extra: <String, dynamic>{'skipAuth': skipAuth}),
        ));
  }

  Future<Map<String, dynamic>> putJson(
    String path, {
    Map<String, dynamic>? data,
  }) async {
    return _send(() => _dio.put<dynamic>(path, data: data));
  }

  Future<Map<String, dynamic>> patchJson(
    String path, {
    Map<String, dynamic>? data,
  }) async {
    return _send(() => _dio.patch<dynamic>(path, data: data));
  }

  Future<Map<String, dynamic>> deleteJson(
    String path, {
    Map<String, dynamic>? data,
    Map<String, dynamic>? queryParameters,
  }) async {
    return _send(() => _dio.delete<dynamic>(
          path,
          data: data,
          queryParameters: queryParameters,
        ));
  }

  Future<Map<String, dynamic>> postMultipart(
    String path, {
    required FormData formData,
    void Function(int sent, int total)? onSendProgress,
  }) async {
    return _send(() => _dio.post<dynamic>(
          path,
          data: formData,
          onSendProgress: onSendProgress,
        ));
  }

  Future<Map<String, dynamic>> _send(
    Future<Response<dynamic>> Function() call,
  ) async {
    try {
      final response = await call();
      final body = response.data;
      if (body == null || body == '') {
        return const <String, dynamic>{};
      }
      if (body is Map<String, dynamic>) {
        return body;
      }
      throw const ApiException(
        code: 'INVALID_RESPONSE',
        message: 'Unexpected response format from server.',
      );
    } on DioException catch (error) {
      throw _mapDioException(error);
    }
  }

  ApiException _mapDioException(DioException error) {
    final statusCode = error.response?.statusCode;
    final data = error.response?.data;
    if (error.response != null) {
      return ApiException.fromResponseBody(
        statusCode: statusCode,
        data: data,
        fallbackMessage: error.message ?? 'Server returned HTTP $statusCode.',
      );
    }
    return ApiException(
      code: 'NETWORK_ERROR',
      message: error.type == DioExceptionType.connectionTimeout ||
              error.type == DioExceptionType.receiveTimeout
          ? 'Connection timed out. Check your network and try again.'
          : 'Unable to reach server. Check your connection and try again.',
    );
  }
}

final apiClientProvider = Provider<ApiClient>((ref) {
  final storage = ref.watch(tokenStorageProvider);
  if (AppConfig.demoAuthMode) {
    final demoBackend = ref.watch(demoBackendProvider);
    final dio = Dio(
      BaseOptions(
        baseUrl: 'https://demo.trashly.local/api/v1',
        headers: const <String, String>{'Accept': 'application/json'},
      ),
    )..httpClientAdapter = demoBackend;
    final rawDio = Dio()..httpClientAdapter = demoBackend;
    return ApiClient(
      tokenStorage: storage,
      baseUrl: 'https://demo.trashly.local/api/v1',
      dioOverride: dio,
      rawDioOverride: rawDio,
    );
  }
  return ApiClient(tokenStorage: storage);
});
