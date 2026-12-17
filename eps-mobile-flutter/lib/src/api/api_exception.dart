import 'package:dio/dio.dart';
import '../l10n/lang.dart';

/// A backend or transport error, normalized so the UI can show one string and
/// optionally branch on structured fields.
///
/// The Express controllers are inconsistent: some return `{ message }`, some
/// `{ error }`, some `{ errors: [{ msg }] }` (express-validator). This flattens
/// all three.
class ApiException implements Exception {
  ApiException(
    this.message, {
    this.statusCode,
    this.data,
  });

  final String message;
  final int? statusCode;
  final Map<String, dynamic>? data;

  /// `POST /citizen/login` returns this when the account exists but the email
  /// isn't verified yet — the caller should route to the verify screen.
  bool get notVerified => data?['notVerified'] == true;

  String? get emailFromBody => data?['email'] as String?;

  /// 428 from any authenticated endpoint: the account has to choose its own password first.
  /// (The API uses 428 for nothing else, so the status alone is enough when the reply's body was lost on the way.)
  bool get mustChangePassword => statusCode == 428;

  factory ApiException.fromDio(DioException e) {
    final res = e.response;
    final body = res?.data;

    if (body is Map<String, dynamic>) {
      final validator = body['errors'];
      final firstValidator = validator is List && validator.isNotEmpty
          ? (validator.first as Map)['msg'] as String?
          : null;

      final message = firstValidator ??
          body['message'] as String? ??
          body['error'] as String? ??
          _fallbackForStatus(res?.statusCode) ??
          e.message ??
          'Something went wrong.';

      return ApiException(
        message,
        statusCode: res?.statusCode,
        data: body,
      );
    }

    if (e.type == DioExceptionType.connectionTimeout ||
        e.type == DioExceptionType.receiveTimeout ||
        e.type == DioExceptionType.connectionError) {
      return ApiException(
        'Cannot reach the server. Check your connection and try again.',
        statusCode: res?.statusCode,
      );
    }

    // A reply that is not the API's own: the city's gateway puts its HTML page in place of every error, so the status
    // code is all there is to go on.
    return ApiException(
      _forStatusOnly(res?.statusCode, e.requestOptions.path) ??
          e.message ??
          'Something went wrong.',
      statusCode: res?.statusCode,
    );
  }

  static String? _forStatusOnly(int? code, String path) {
    if (code == null) return null;
    final signingIn = path.endsWith('/login');
    if (code >= 500) return tr('Server error. Please try again later.');
    return switch (code) {
      400 ||
      422 =>
        tr('That was not accepted. Check what you entered and try again.'),
      401 => signingIn
          ? tr('Wrong email or password.')
          : tr('Your session has expired. Please sign in again.'),
      403 => signingIn
          ? tr(
              'Sign-in was refused. If you just registered, verify your email first.')
          : tr('You are not allowed to do that.'),
      404 => tr('Not found.'),
      409 => tr(
          'That could not be done. It may already be done, or the email is already registered.'),
      413 => tr('The file is too large.'),
      428 => tr('Choose a new password first.'),
      429 => tr('Too many attempts. Please wait a few minutes and try again.'),
      _ => tr('Something went wrong.'),
    };
  }

  static String? _fallbackForStatus(int? code) {
    switch (code) {
      case 401:
      case 403:
        return 'Your session has expired. Please sign in again.';
      case 404:
        return 'Not found.';
      case 500:
        return 'Server error. Please try again later.';
      default:
        return null;
    }
  }

  @override
  String toString() => 'ApiException($statusCode): $message';
}
