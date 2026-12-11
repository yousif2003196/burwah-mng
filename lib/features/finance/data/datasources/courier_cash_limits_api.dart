import 'package:dio/dio.dart';

import 'package:barwah_app/core/di/injection_container.dart';
import 'package:barwah_app/core/network/api_consumer.dart';

double _n(Object? v) => v is num ? v.toDouble() : double.tryParse('$v') ?? 0;
String _s(Object? v) => v == null || '$v' == 'null' ? '' : '$v'.trim();

/// The cash limit of all couriers (governorateId 0) or of one governorate.
class CashPolicy {
  CashPolicy(Map<String, dynamic> j)
      : governorateId = (j['governorateId'] as num?)?.toInt() ?? 0,
        name = _s(j['name']),
        generalLimit = _n(j['generalLimit']),
        alertPercent = (j['alertPercent'] as num?)?.toInt() ?? 80,
        stopCashAtLimit = j['stopCashAtLimit'] != false;

  final int governorateId;
  final String name;
  final double generalLimit;
  final int alertPercent;
  final bool stopCashAtLimit;
}

/// A courier, with his own limit when he has one.
class CourierCashLimit {
  CourierCashLimit(Map<String, dynamic> j)
      : courierId = (j['courierId'] as num?)?.toInt() ?? 0,
        name = _s(j['name']),
        image = _s(j['image']).isEmpty ? null : _s(j['image']),
        phone = _s(j['phone']),
        governorate = _s(j['governorate']),
        limit = j['limit'] is num ? (j['limit'] as num).toDouble() : null,
        cashInHand = _n(j['cashInHand']);

  final int courierId;
  final String name;
  final String? image;
  final String phone;
  final String governorate;
  final double? limit;
  final double cashInHand;
}

class CourierCashLimitsData {
  CourierCashLimitsData(Map<String, dynamic> j)
      : general = CashPolicy({...j, 'governorateId': 0}),
        governorates = [
          for (final g in (j['governorates'] as List? ?? const []))
            if (g is Map) CashPolicy(Map<String, dynamic>.from(g)),
        ],
        allGovernorates = [
          for (final g in (j['allGovernorates'] as List? ?? const []))
            if (g is Map) (id: (g['id'] as num?)?.toInt() ?? 0, name: _s(g['name']), nameEn: _s(g['nameEn'])),
        ],
        overrides = [
          for (final c in (j['overrides'] as List? ?? const []))
            if (c is Map) CourierCashLimit(Map<String, dynamic>.from(c)),
        ];

  final CashPolicy general;
  final List<CashPolicy> governorates;
  final List<({int id, String name, String nameEn})> allGovernorates;
  final List<CourierCashLimit> overrides;
}

/// حدود العهدة اللي المدير المالي بيتحكم فيها (`api/CourierCashLimits`).
class CourierCashLimitsApi {
  CourierCashLimitsApi({ApiConsumer? apiConsumer}) : _api = apiConsumer ?? sl<ApiConsumer>(instanceName: 'berwah');

  final ApiConsumer _api;
  static const _base = 'api/CourierCashLimits';

  Future<CourierCashLimitsData> load() => _guard(() async {
        final res = await _api.get<Object>(_base);
        return CourierCashLimitsData(_data(res.data));
      });

  /// [governorateId] 0 = the general limit for every governorate.
  Future<String> savePolicy(int governorateId, {required double limit, required int alertPercent, required bool stopAtLimit}) =>
      _guard(() async {
        final res = await _api.put<Object>('$_base/policies/$governorateId',
            data: {'generalLimit': limit, 'alertPercent': alertPercent, 'stopCashAtLimit': stopAtLimit});
        return _message(res.data, 'اتحفظ');
      });

  Future<String> removePolicy(int governorateId) => _guard(() async {
        final res = await _api.dio.delete<Object>('$_base/policies/$governorateId');
        return _message(res.data, 'اتشال');
      });

  Future<List<CourierCashLimit>> searchCouriers(String query) => _guard(() async {
        final res = await _api.get<Object>('$_base/couriers', queryParameters: {'q': query});
        final body = res.data is Map ? Map<String, dynamic>.from(res.data as Map) : <String, dynamic>{};
        return [
          for (final c in (body['data'] as List? ?? const []))
            if (c is Map) CourierCashLimit(Map<String, dynamic>.from(c)),
        ];
      });

  /// [limit] null = back to the governorate / general limit.
  Future<String> setCourierLimit(int courierId, double? limit) => _guard(() async {
        final res = await _api.put<Object>('$_base/couriers/$courierId', data: {'limit': limit});
        return _message(res.data, 'اتحفظ');
      });

  static Map<String, dynamic> _data(Object? body) {
    final map = body is Map ? Map<String, dynamic>.from(body) : <String, dynamic>{};
    return map['data'] is Map ? Map<String, dynamic>.from(map['data'] as Map) : <String, dynamic>{};
  }

  static String _message(Object? body, String fallback) {
    final m = body is Map ? '${body['message'] ?? ''}'.trim() : '';
    return m.isEmpty || m == 'null' ? fallback : m;
  }

  static Future<T> _guard<T>(Future<T> Function() call) async {
    try {
      return await call();
    } on DioException catch (e) {
      final body = e.response?.data;
      final m = body is Map ? '${body['message'] ?? body['title'] ?? ''}'.trim() : '';
      throw StateError(m.isNotEmpty && m != 'null'
          ? m
          : e.response == null
              ? 'تعذر الاتصال بالسيرفر. تأكد من الإنترنت وحاول تاني.'
              : 'حصل خطأ (${e.response?.statusCode}).');
    }
  }
}
