import 'package:barwah_app/core/network/api_consumer.dart';
import 'package:barwah_app/features/auth/data/datasources/auth_api_data_source.dart';
import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';

class _LockedApi extends ApiConsumer {
  _LockedApi(this.body) : super(baseUrl: 'http://localhost');

  final Object? body;
  int calls = 0;

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);

  @override
  Future<Response<T>> post<T>(
    String path, {
    Object? data,
    Map<String, dynamic>? queryParameters,
    Map<String, dynamic>? headers,
  }) async {
    calls++;
    final options = RequestOptions(path: path);
    throw DioException(
      requestOptions: options,
      response: Response<Object?>(
        requestOptions: options,
        statusCode: 429,
        data: body,
      ),
    );
  }
}

void main() {
  test('a locked account shows the server message and stops', () async {
    const message = 'محاولات كتير غلط. جرّب تاني بعد 15 دقيقة';
    final api = _LockedApi({'code': 'login_locked', 'message': message});
    await expectLater(
      AuthApiDataSource(apiConsumer: api).login('a@b.com', 'x'),
      throwsA(isA<ApiLoginRejected>()
          .having((e) => e.message, 'message', message)
          .having((e) => e.credentialsWrong, 'credentialsWrong', isFalse)),
    );
    expect(api.calls, 1);
  });

  test('a 429 without a body still gives a clear message', () async {
    await expectLater(
      AuthApiDataSource(apiConsumer: _LockedApi(null)).login('a@b.com', 'x'),
      throwsA(isA<ApiLoginRejected>()
          .having((e) => e.message, 'message', isNotEmpty)),
    );
  });
}
