import 'package:dartz/dartz.dart';
import 'package:dio/dio.dart';

import 'package:barwah_app/core/errors/failure_mapper.dart';
import 'package:barwah_app/core/errors/failures.dart';
import 'package:barwah_app/core/network/api_consumer.dart';

/// Thin client for the operations APIs (couriers supervisor, traffic manager,
/// supervisor wallet). Every endpoint answers `{status, message, data}`; the
/// helpers return `data` and turn any error into a [ServerFailure] carrying
/// the server's Arabic message, whatever the status code (403 / 404 / 400).
class OpsApi {
  OpsApi(this.apiConsumer);

  final ApiConsumer apiConsumer;

  Future<Object?> get(String path, {Map<String, Object?>? query}) async {
    final response = await apiConsumer.get<Object?>(
      path,
      queryParameters: query == null
          ? null
          : (Map.of(query)..removeWhere((_, v) => v == null || v == '')),
    );
    return _data(response.data);
  }

  Future<OpsResult> post(String path, [Object? body]) async =>
      OpsResult.from((await apiConsumer.post<Object?>(path, data: body ?? const {})).data);

  Future<OpsResult> put(String path, [Object? body]) async =>
      OpsResult.from((await apiConsumer.put<Object?>(path, data: body ?? const {})).data);

  Future<OpsResult> delete(String path) async =>
      OpsResult.from((await apiConsumer.dio.delete<Object?>(path)).data);

  static Object? _data(Object? body) => body is Map ? body['data'] : body;

  /// Runs [call] and maps errors to a [Failure] with the server message.
  static Future<Either<Failure, T>> guard<T>(Future<T> Function() call) async {
    try {
      return Right(await call());
    } on DioException catch (error) {
      final message = serverMessageOf(error.response?.data);
      final body = error.response?.data;
      if (error.response?.statusCode == 409 && body is Map && body['code'] == 'shared_city') {
        return Left(SharedCityFailure(message ?? 'المدينة دي عليها مشرف من نفس النوع'));
      }
      if (message != null && error.type == DioExceptionType.badResponse) {
        return Left(ServerFailure(message));
      }
      if (error.response?.statusCode == 403) {
        return const Left(ServerFailure('مش مسموح لحسابك بالإجراء ده'));
      }
      return Left(failureFrom(error));
    } on Object catch (error) {
      return Left(failureFrom(error));
    }
  }
}

/// Result of an action: the server message plus optional `data`.
class OpsResult {
  final String message;
  final Object? data;

  const OpsResult(this.message, [this.data]);

  factory OpsResult.from(Object? body) {
    if (body is Map) {
      return OpsResult('${body['message'] ?? ''}'.trim(), body['data']);
    }
    return const OpsResult('');
  }
}

Map<String, dynamic> asJson(Object? value) {
  if (value is Map<String, dynamic>) return value;
  if (value is Map) return value.map((k, v) => MapEntry('$k', v));
  return const {};
}

List<Map<String, dynamic>> asJsonList(Object? value) {
  if (value is! List) return const [];
  return value.whereType<Map>().map(asJson).toList();
}
