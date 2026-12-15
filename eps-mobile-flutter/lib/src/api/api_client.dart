import 'package:dio/dio.dart';

import '../config/app_config.dart';
import '../config/env.dart';
import 'api_exception.dart';

/// Thin wrapper around a configured [Dio]. Mirrors `src/boot/axios.js`:
///  - every request carries the `api` key header
///  - a bearer token is attached when available
///  - a 401/403 with an auth-ish body triggers [onUnauthorized] (logout + redirect)
class ApiClient {
  ApiClient() {
    _dio = Dio(
      BaseOptions(
        baseUrl: AppConfig.apiBaseUrl,
        connectTimeout: const Duration(seconds: 15),
        receiveTimeout: const Duration(seconds: 60),
        headers: {'api': Env.apiKey, 'X-Eps-Keep-Errors': '1'},
      ),
    );

    _dio.interceptors.add(
      InterceptorsWrapper(
        onRequest: (options, handler) {
          final token = tokenProvider?.call();
          if (token != null && token.isNotEmpty) {
            options.headers['Authorization'] = 'Bearer $token';
          }
          handler.next(options);
        },
        // The city's gateway swaps every error for its own web page. So that this app still learns what was wrong, the API
        // sends it a refusal as a "200" with the real status beside it; here it becomes the error it is.
        onResponse: (response, handler) {
          final real =
              int.tryParse(response.headers.value('x-eps-status') ?? '');
          if (real == null) return handler.next(response);
          response.statusCode = real;
          handler.reject(
            DioException.badResponse(
              statusCode: real,
              requestOptions: response.requestOptions,
              response: response,
            ),
            true, // on to onError below, like any other error
          );
        },
        onError: (e, handler) {
          final status = e.response?.statusCode;
          final body = e.response?.data;
          // Behind the city's gateway the body of an error is replaced by a web page. Then a 401 on a request that
          // carried a token (and was not a sign-in) still means the session is over: the API uses 401 for nothing else.
          final isAuthError = body is Map
              ? (status == 401 || status == 403) && _looksLikeAuthFailure(body)
              : status == 401 &&
                  e.requestOptions.headers['Authorization'] != null &&
                  !e.requestOptions.path.endsWith('/login');
          if (isAuthError) {
            onUnauthorized?.call();
          }
          // 428: a seeded account that still has its temporary password (see ChangePasswordScreen)
          if (status == 428) {
            onPasswordChangeRequired?.call();
          }
          handler.next(e);
        },
      ),
    );
  }

  late final Dio _dio;
  Dio get dio => _dio;

  /// Wired by [AuthController] once it has loaded the persisted session.
  String? Function()? tokenProvider;
  void Function()? onUnauthorized;
  void Function()? onPasswordChangeRequired;

  // What the API says when the SESSION itself is no longer good (see middlewares/AuthMiddleware.js). Anything else, like a wrong
  // password or a refused action, is shown by the screen that asked and does not sign the person out.
  static const _sessionErrors = {
    'No token provided',
    'Token not properly formatted',
    'Token expired',
    'Failed to authenticate token',
    'Account disabled',
    'Session invalidated',
    'API key is missing',
    'Invalid API key',
  };

  static bool _looksLikeAuthFailure(Map body) =>
      _sessionErrors.contains((body['error'] ?? '').toString());

  Future<Response<T>> get<T>(
    String path, {
    Map<String, dynamic>? query,
  }) =>
      _wrap(() => _dio.get<T>(path, queryParameters: query));

  Future<Response<T>> post<T>(
    String path, {
    Object? body,
    Map<String, dynamic>? query,
  }) =>
      _wrap(() => _dio.post<T>(path, data: body, queryParameters: query));

  Future<Response<T>> patch<T>(
    String path, {
    Object? body,
  }) =>
      _wrap(() => _dio.patch<T>(path, data: body));

  Future<Response<T>> delete<T>(
    String path, {
    Object? body,
  }) =>
      _wrap(() => _dio.delete<T>(path, data: body));

  Future<Response<T>> _wrap<T>(Future<Response<T>> Function() run) async {
    try {
      return await run();
    } on DioException catch (e) {
      throw ApiException.fromDio(e);
    }
  }
}
