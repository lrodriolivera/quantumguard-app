import 'dart:async';

import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';

import '../../config/app_config.dart';

class ApiException implements Exception {
  ApiException(this.message, {this.statusCode, this.type = 'error'});

  final String message;
  final int? statusCode;
  final String type;

  @override
  String toString() => message;
}

class TokenStorage {
  TokenStorage({FlutterSecureStorage? storage})
      : _storage = storage ?? const FlutterSecureStorage();

  final FlutterSecureStorage _storage;
  static const String _accessKey = 'qg_access_token';
  static const String _refreshKey = 'qg_refresh_token';
  static const String _biometricUnlockKey = 'qg_biometric_unlock_enabled';

  Future<String?> getAccessToken() => _storage.read(key: _accessKey);
  Future<String?> getRefreshToken() => _storage.read(key: _refreshKey);

  /// Whether the saved session (this device's copy of the login) should be
  /// gated behind a fingerprint/face challenge. Persisted in the same
  /// Keystore-backed store as the tokens it protects.
  Future<bool> isBiometricUnlockEnabled() async =>
      (await _storage.read(key: _biometricUnlockKey)) == 'true';

  Future<void> setBiometricUnlockEnabled(bool enabled) => enabled
      ? _storage.write(key: _biometricUnlockKey, value: 'true')
      : _storage.delete(key: _biometricUnlockKey);

  Future<void> saveTokens({
    required String accessToken,
    required String refreshToken,
  }) async {
    await _storage.write(key: _accessKey, value: accessToken);
    await _storage.write(key: _refreshKey, value: refreshToken);
  }

  Future<void> clear() async {
    await _storage.delete(key: _accessKey);
    await _storage.delete(key: _refreshKey);
  }

  Future<bool> hasTokens() async =>
      (await _storage.read(key: _accessKey)) != null;
}

/// Dio client with JWT bearer injection and single-flight token refresh.
class ApiClient {
  ApiClient(
      {TokenStorage? tokenStorage,
      Dio? dio,
      @visibleForTesting String? baseUrlOverride})
      : _tokens = tokenStorage ?? TokenStorage() {
    final baseUrl = baseUrlOverride ?? AppConfig.apiBaseUrl;
    _dio = dio ??
        Dio(BaseOptions(
          baseUrl: baseUrl,
          connectTimeout: AppConfig.connectTimeout,
          receiveTimeout: AppConfig.requestTimeout,
          sendTimeout: AppConfig.requestTimeout,
        ));
    _authInterceptor = InterceptorsWrapper(
      onRequest: (options, handler) async {
        final token = await _tokens.getAccessToken();
        if (token != null && token.isNotEmpty) {
          options.headers['Authorization'] = 'Bearer $token';
        }
        handler.next(options);
      },
      onError: (error, handler) async {
        final isAuthCall = error.requestOptions.path.contains('/auth/');
        if (error.response?.statusCode == 401 && !isAuthCall) {
          try {
            await _refreshTokens();
            final options = error.requestOptions;
            final token = await _tokens.getAccessToken();
            if (token != null && token.isNotEmpty) {
              options.headers['Authorization'] = 'Bearer $token';
              final retry = await _dio.fetch<dynamic>(options);
              return handler.resolve(retry);
            }
          } catch (_) {
            await _invalidateSession();
          }
        }
        handler.next(error);
      },
    );
    _dio.interceptors.add(_authInterceptor);
  }

  late final Dio _dio;
  final TokenStorage _tokens;
  late final Interceptor _authInterceptor;

  Completer<void>? _refreshInFlight;
  VoidCallback? onSessionExpired;

  Future<void> _refreshTokens() async {
    final inFlight = _refreshInFlight;
    if (inFlight != null) return inFlight.future;
    final completer = Completer<void>();
    _refreshInFlight = completer;
    try {
      final refreshToken = await _tokens.getRefreshToken();
      if (refreshToken == null || refreshToken.isEmpty) {
        throw StateError('No refresh token');
      }
      final response = await _dio.post<dynamic>(
        '/auth/refresh',
        data: {'refreshToken': refreshToken},
        options: Options(extra: {'skipAuth': true}),
      );
      final data = response.data is Map<String, dynamic>
          ? response.data as Map<String, dynamic>
          : const <String, dynamic>{};
      final access = data['accessToken'] as String?;
      final refresh = data['refreshToken'] as String?;
      if (access == null || access.isEmpty || refresh == null) {
        throw StateError('Refresh response malformed');
      }
      await _tokens.saveTokens(accessToken: access, refreshToken: refresh);
      completer.complete();
    } catch (e) {
      completer.completeError(e);
      rethrow;
    } finally {
      _refreshInFlight = null;
    }
  }

  Future<void> _invalidateSession() async {
    await _tokens.clear();
    onSessionExpired?.call();
  }

  String describeError(Object error) {
    if (error is DioException) {
      final data = error.response?.data;
      if (data is Map<String, dynamic>) {
        final m = data['message'] ?? data['error'];
        if (m is String && m.isNotEmpty) return m;
      }
      return switch (error.type) {
        DioExceptionType.connectionTimeout ||
        DioExceptionType.sendTimeout ||
        DioExceptionType.receiveTimeout =>
          'Tiempo de espera agotado. Inténtalo de nuevo.',
        DioExceptionType.connectionError =>
          'Sin conexión al servidor. Comprueba tu red.',
        _ => 'Error de red. Inténtalo de nuevo.',
      };
    }
    if (error is FormatException) return 'Formato de archivo no válido.';
    return error.toString();
  }

  // ----- HTTP verbs -----

  Future<Map<String, dynamic>> get(
    String path, {
    Map<String, dynamic>? queryParameters,
  }) async {
    final response = await _dio.get<dynamic>(
      path,
      queryParameters: queryParameters,
    );
    return _asMap(response.data, path);
  }

  Future<Map<String, dynamic>> post(
    String path, {
    Object? data,
    Map<String, dynamic>? queryParameters,
    Duration? receiveTimeout,
  }) async {
    final response = await _dio.post<dynamic>(
      path,
      data: data,
      queryParameters: queryParameters,
      options: receiveTimeout == null
          ? null
          : Options(receiveTimeout: receiveTimeout),
    );
    return _asMap(response.data, path);
  }

  Future<Map<String, dynamic>> put(String path, {Object? data}) async {
    final response = await _dio.put<dynamic>(path, data: data);
    return _asMap(response.data, path);
  }

  Future<Map<String, dynamic>> delete(String path) async {
    final response = await _dio.delete<dynamic>(path);
    return _asMap(response.data, path);
  }

  Future<Uint8List> getBytes(
    String path, {
    Map<String, dynamic>? queryParameters,
  }) async {
    final response = await _dio.get<List<int>>(
      path,
      queryParameters: queryParameters,
      options: Options(responseType: ResponseType.bytes),
    );
    return Uint8List.fromList(response.data ?? const <int>[]);
  }

  Map<String, dynamic> _asMap(Object? data, String path) {
    if (data is Map<String, dynamic>) return data;
    throw DioException(
      requestOptions: RequestOptions(path: path),
      error: 'Respuesta inesperada del servidor',
    );
  }

  Future<void> clearSession() => _tokens.clear();
  Future<bool> hasStoredSession() => _tokens.hasTokens();
  TokenStorage get tokens => _tokens;
}
