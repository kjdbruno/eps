import 'dart:convert';
import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:eps_mobile/src/api/api_client.dart';
import 'package:eps_mobile/src/api/api_exception.dart';
import 'package:eps_mobile/src/realtime/socket_service.dart';
import 'package:flutter_test/flutter_test.dart';

/// Answers every request the way the API does for a client that asked to keep its errors.
class _Answer implements HttpClientAdapter {
  _Answer(this.body, this.realStatus);
  final Map<String, Object> body;
  final int? realStatus;
  RequestOptions? asked;

  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<Uint8List>? requestStream,
    Future<void>? cancelFuture,
  ) async {
    asked = options;
    return ResponseBody.fromString(
      jsonEncode(body),
      200,
      headers: {
        Headers.contentTypeHeader: [Headers.jsonContentType],
        if (realStatus != null) 'x-eps-status': ['$realStatus'],
      },
    );
  }

  @override
  void close({bool force = false}) {}
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('a refusal sent as 200 is the error it really is', () async {
    final api = ApiClient();
    final answer = _Answer({'message': 'Invalid email or password.'}, 401);
    api.dio.httpClientAdapter = answer;
    var signedOut = false;
    api.onUnauthorized = () => signedOut = true;

    await expectLater(
      api.post<dynamic>('/citizen/login', body: {}),
      throwsA(
        isA<ApiException>()
            .having((e) => e.statusCode, 'status', 401)
            .having((e) => e.message, 'message', 'Invalid email or password.'),
      ),
    );
    expect(signedOut, isFalse);
    expect(answer.asked?.headers['X-Eps-Keep-Errors'], '1');
  });

  test('an expired session still signs out, and 428 still asks for a password',
      () async {
    final api = ApiClient();
    var signedOut = false;
    var newPassword = false;
    api.onUnauthorized = () => signedOut = true;
    api.onPasswordChangeRequired = () => newPassword = true;

    api.dio.httpClientAdapter = _Answer({'error': 'Token expired'}, 401);
    await expectLater(api.get<dynamic>('/notification'), throwsException);
    api.dio.httpClientAdapter = _Answer({'mustChangePassword': true}, 428);
    await expectLater(api.get<dynamic>('/notification'), throwsException);

    expect(signedOut, isTrue);
    expect(newPassword, isTrue);
  });

  test('an ordinary answer is left alone', () async {
    final api = ApiClient();
    api.dio.httpClientAdapter = _Answer({'data': 'ok'}, null);
    final res = await api.get<Map<String, dynamic>>('/complaint/public/feed');
    expect(res.data, {'data': 'ok'});
  });

  test('without a live connection the app asks, and screens reload', () async {
    final socket = SocketService();
    var asked = 0;
    final reloads = <String>[];
    socket.onCheck = () async => asked++;
    final sub = socket.changes.listen(reloads.add);

    await socket.checkWhenNotLive();
    await Future<void>.delayed(Duration.zero);

    expect(asked, 1);
    expect(reloads, ['*']);
    await sub.cancel();
  });
}
