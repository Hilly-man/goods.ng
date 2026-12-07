import 'dart:async';

import 'package:cookie_jar/cookie_jar.dart';
import 'package:dio/dio.dart';
import 'package:dio_cookie_manager/dio_cookie_manager.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:path_provider/path_provider.dart';

import '../config.dart';
import 'api_exception.dart';

/// HTTP client for the Goods.ng API.
///
/// - Access token is short-lived (15 min) and kept in secure storage.
/// - Refresh token is an httpOnly cookie, persisted through [PersistCookieJar].
/// - A `401 token_expired` triggers one silent refresh + retry.
class ApiClient {
  ApiClient._(this._dio, this._jar, this._storage);

  final Dio _dio;
  final CookieJar _jar;
  final FlutterSecureStorage _storage;

  String? _accessToken;
  Future<bool>? _refreshing;
  static const _tokenKey = 'goodsng_access_token';

  static const _csrf = {'X-Requested-With': 'goodsng'};

  static Future<ApiClient> create() async {
    final dir = await getApplicationSupportDirectory();
    final jar = PersistCookieJar(
      ignoreExpires: false,
      storage: FileStorage('${dir.path}/goodsng_cookies.json'),
    );

    final dio = Dio(
      BaseOptions(
        baseUrl: AppConfig.apiBaseUrl,
        connectTimeout: const Duration(seconds: 20),
        receiveTimeout: const Duration(seconds: 40),
        sendTimeout: const Duration(seconds: 40),
        headers: {'Accept': 'application/json'},
      ),
    );

    const storage = FlutterSecureStorage();
    final client = ApiClient._(dio, jar, storage);
    client._accessToken = await storage.read(key: _tokenKey);
    dio.interceptors.add(CookieManager(jar));
    dio.interceptors.add(client._authInterceptor());
    return client;
  }

  String? get accessToken => _accessToken;
  bool get hasToken => _accessToken != null && _accessToken!.isNotEmpty;

  Future<void> useAccessToken(String? token) => _setToken(token);

  Future<void> _setToken(String? token) async {
    _accessToken = token;
    if (token == null || token.isEmpty) {
      await _storage.delete(key: _tokenKey);
    } else {
      await _storage.write(key: _tokenKey, value: token);
    }
  }

  Interceptor _authInterceptor() => InterceptorsWrapper(
    onRequest: (options, handler) {
      if (hasToken && !options.headers.containsKey('Authorization')) {
        options.headers['Authorization'] = 'Bearer $_accessToken';
      }
      handler.next(options);
    },
    onError: (error, handler) async {
      final response = error.response;
      final code = _errorCode(response);
      final path = error.requestOptions.path;
      final shouldRefresh =
          response?.statusCode == 401 &&
          code == 'token_expired' &&
          !path.contains('/auth/refresh') &&
          error.requestOptions.extra['retried'] != true;

      if (shouldRefresh && await refreshSession()) {
        final request = error.requestOptions;
        request.extra['retried'] = true;
        request.headers['Authorization'] = 'Bearer $_accessToken';
        try {
          final retried = await _dio.fetch<dynamic>(request);
          return handler.resolve(retried);
        } catch (_) {
          // Fall through and surface the original error.
        }
      }
      handler.next(error);
    },
  );

  String? _errorCode(Response<dynamic>? response) {
    final data = response?.data;
    if (data is Map && data['error'] is Map) {
      return data['error']['code']?.toString();
    }
    return null;
  }

  /// Rotates the refresh token. Returns false when the session is gone.
  Future<bool> refreshSession() {
    _refreshing ??= _doRefresh().whenComplete(() => _refreshing = null);
    return _refreshing!;
  }

  Future<bool> _doRefresh() async {
    try {
      final response = await _dio.post<dynamic>(
        '/auth/refresh',
        options: Options(headers: _csrf),
      );
      final token = response.data is Map ? response.data['access_token'] : null;
      if (token is String && token.isNotEmpty) {
        await _setToken(token);
        return true;
      }
      await _setToken(null);
      return false;
    } on DioException {
      await _setToken(null);
      return false;
    }
  }

  Future<Map<String, dynamic>> getJson(
    String path, {
    Map<String, dynamic>? query,
  }) async {
    final data = await get(path, query: query);
    return (data as Map).cast<String, dynamic>();
  }

  Future<List<dynamic>> getList(
    String path, {
    Map<String, dynamic>? query,
  }) async {
    final data = await get(path, query: query);
    return data as List<dynamic>;
  }

  Future<dynamic> get(String path, {Map<String, dynamic>? query}) async {
    try {
      final response = await _dio.get<dynamic>(
        path,
        queryParameters: _clean(query),
      );
      return response.data;
    } on DioException catch (e) {
      throw _mapError(e);
    }
  }

  Future<dynamic> post(
    String path, {
    Object? body,
    Map<String, dynamic>? query,
  }) async {
    try {
      final response = await _dio.post<dynamic>(
        path,
        data: body,
        queryParameters: _clean(query),
      );
      return response.data;
    } on DioException catch (e) {
      throw _mapError(e);
    }
  }

  Future<dynamic> patch(String path, {Object? body}) async {
    try {
      final response = await _dio.patch<dynamic>(path, data: body);
      return response.data;
    } on DioException catch (e) {
      throw _mapError(e);
    }
  }

  Future<dynamic> delete(String path, {Object? body}) async {
    try {
      final response = await _dio.delete<dynamic>(path, data: body);
      return response.data;
    } on DioException catch (e) {
      throw _mapError(e);
    }
  }

  Future<dynamic> uploadForm(
    String path, {
    required Map<String, String> fields,
    required String filePath,
    String fileField = 'file',
  }) async {
    try {
      final form = FormData.fromMap({
        ...fields,
        fileField: await MultipartFile.fromFile(
          filePath,
          filename: filePath.split('/').last,
        ),
      });
      final response = await _dio.post<dynamic>(path, data: form);
      return response.data;
    } on DioException catch (e) {
      throw _mapError(e);
    }
  }

  Future<dynamic> upload(
    String path, {
    required List<String> filePaths,
    String field = 'files',
  }) async {
    try {
      final files = <MapEntry<String, MultipartFile>>[];
      for (final filePath in filePaths) {
        files.add(
          MapEntry(
            field,
            await MultipartFile.fromFile(
              filePath,
              filename: filePath.split('/').last,
            ),
          ),
        );
      }
      final form = FormData.fromMap({});
      for (final f in files) {
        form.files.add(f);
      }
      final response = await _dio.post<dynamic>(path, data: form);
      return response.data;
    } on DioException catch (e) {
      throw _mapError(e);
    }
  }

  Map<String, dynamic>? _clean(Map<String, dynamic>? query) {
    if (query == null) return null;
    final out = <String, dynamic>{};
    query.forEach((key, value) {
      if (value == null) return;
      if (value is String && value.isEmpty) return;
      if (value is List && value.isEmpty) return;
      out[key] = value;
    });
    return out.isEmpty ? null : out;
  }

  ApiException _mapError(DioException error) {
    final response = error.response;
    final data = response?.data;

    if (data is Map && data['error'] is Map) {
      final err = data['error'] as Map;
      final fields = <String, String>{};
      final details = err['details'];
      if (details is List) {
        for (final item in details) {
          if (item is Map && item['field'] != null) {
            final message = (item['message'] ?? 'Invalid value')
                .toString()
                .replaceFirst('Value error, ', '');
            fields[item['field'].toString()] = message;
          }
        }
      }
      return ApiException(
        (err['message'] ?? 'Something went wrong').toString(),
        statusCode: response?.statusCode,
        code: (err['code'] ?? 'error').toString(),
        fieldErrors: fields,
      );
    }

    if (response?.statusCode == 401) {
      return ApiException(
        'Please sign in to continue.',
        statusCode: 401,
        code: 'unauthorized',
      );
    }

    switch (error.type) {
      case DioExceptionType.connectionTimeout:
      case DioExceptionType.sendTimeout:
      case DioExceptionType.receiveTimeout:
        return ApiException(
          'The connection timed out. Please try again.',
          code: 'timeout',
        );
      case DioExceptionType.connectionError:
        return ApiException(
          'Cannot reach Goods.ng. Check your connection and try again.',
          code: 'network',
        );
      case DioExceptionType.badResponse:
        return ApiException(
          'Server error (${response?.statusCode}). Please try again.',
          statusCode: response?.statusCode,
        );
      default:
        return ApiException(
          'Something went wrong. Please try again.',
          code: 'unknown',
        );
    }
  }

  Future<void> logout() async {
    try {
      await _dio.post<dynamic>(
        '/auth/logout',
        options: Options(headers: _csrf),
      );
    } on DioException {
      // Best effort: local session is cleared regardless.
    }
    await _setToken(null);
    await _jar.deleteAll();
  }
}
