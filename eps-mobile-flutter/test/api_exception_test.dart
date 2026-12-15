import 'package:dio/dio.dart';
import 'package:eps_mobile/src/api/api_exception.dart';
import 'package:flutter_test/flutter_test.dart';

ApiException from(int status, Object? body, [String path = '/complaint']) {
  final request = RequestOptions(path: path);
  return ApiException.fromDio(
    DioException(
      requestOptions: request,
      type: DioExceptionType.badResponse,
      response:
          Response(requestOptions: request, statusCode: status, data: body),
    ),
  );
}

void main() {
  const page = '<html><title>403 Forbidden</title></html>';

  test("the API's own message is shown when it arrives", () {
    expect(
      from(400, {'message': 'Comment content is required.'}).message,
      'Comment content is required.',
    );
  });

  test("a gateway's page is never shown, and each status says something useful",
      () {
    for (final status in [
      400,
      401,
      403,
      404,
      409,
      413,
      422,
      428,
      429,
      500,
      502,
    ]) {
      final message = from(status, page).message;
      expect(message, isNot(contains('<')));
      expect(message.length, lessThan(100));
    }
  });

  test('a wrong password is not called an expired session', () {
    expect(
      from(401, page, '/citizen/login').message,
      'Wrong email or password.',
    );
    expect(
      from(401, page, '/complaint').message,
      contains('session has expired'),
    );
  });

  test('a forced password change is still noticed without the body', () {
    expect(from(428, page).mustChangePassword, isTrue);
  });
}
