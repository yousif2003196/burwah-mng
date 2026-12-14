import 'package:dio/dio.dart';

import 'package:barwah_app/core/di/injection_container.dart';
import 'package:barwah_app/core/network/api_consumer.dart';
import 'package:barwah_app/core/network/api_endpoints.dart';

/// المدير التنفيذي: أنواع مديرين الحركة (تجار / تشغيلي / عام)، إنشاء حسابات
/// المشرفين تحتهم، وطلبات إضافة مشرف اللي بيبعتها مديرين الحركة.
ApiConsumer get _api => sl<ApiConsumer>(instanceName: 'berwah');

typedef Json = Map<String, dynamic>;

/// أنواع مدير الحركة.
const tmKindMerchants = 'merchants';
const tmKindOperations = 'operations';
const tmKindGeneral = 'general';

/// المشرفين اللي ممكن يتنسبوا للتشغيلي.
const tmOperationsTypes = ['products', 'services', 'wasalny', 'couriers'];

/// حسابات مدير الحركة العام الإجبارية.
const tmGeneralTypes = ['merchants', 'products', 'services', 'wasalny', 'couriers'];

String tmKindAr(String kind) => switch (kind) {
      tmKindMerchants => 'مدير حركة التجار',
      tmKindGeneral => 'مدير الحركة العام',
      _ => 'مدير الحركة التشغيلي',
    };

String supervisorTypeAr(String type) => switch (type) {
      'merchants' => 'مشرف التجار',
      'products' || 'used' => 'مشرف المنتجات',
      'services' => 'مشرف الخدمات',
      'wasalny' => 'مشرف وصلني',
      'couriers' => 'مشرف المناديب',
      _ => type,
    };

/// الصلاحيات الافتراضية لكل نوع (زي TrafficOps.PermissionsOfType).
List<String> defaultPermissionsOf(String type) => type == 'couriers'
    ? const ['accept', 'hold', 'reject', 'suspend', 'escalate', 'broadcast', 'assign', 'cancel_trip', 'zones', 'cash', 'withdraw']
    : const ['accept', 'hold', 'reject', 'suspend', 'escalate', 'withdraw'];

/// مفتاح المنطقة: محافظة×10000+مدينة (المدينة 0 = المحافظة كلها).
int areaKeyOf(int governorateId, [int cityId = 0]) => governorateId * 10000 + cityId;
int governorateOfKey(int key) => key % 10000 == 0 ? key ~/ 10000 : key ~/ 11000;

class PlaceCity {
  const PlaceCity(this.id, this.name);
  final int id;
  final String name;
}

class PlaceGovernorate {
  const PlaceGovernorate(this.id, this.name, this.cities);
  final int id;
  final String name;
  final List<PlaceCity> cities;
}

/// رسالة السيرفر من خطأ dio.
String serverMessage(Object error, String fallback) {
  if (error is DioException) {
    final body = error.response?.data;
    final message = body is Map ? '${body['message'] ?? ''}'.trim() : '';
    if (message.isNotEmpty) return message;
  }
  return fallback;
}

/// تعارض «المدينة عليها مشرف من نفس النوع» (409 shared_city).
bool isSharedCityConflict(Object error) =>
    error is DioException &&
    error.response?.statusCode == 409 &&
    error.response?.data is Map &&
    (error.response!.data as Map)['code'] == 'shared_city';

int _i(Object? v) => v is int ? v : (v is num ? v.toInt() : int.tryParse('${v ?? ''}') ?? 0);
String _s(Object? v) {
  final t = '${v ?? ''}'.trim();
  return t == 'null' ? '' : t;
}

List<String> _strs(Object? v) => v is List ? v.map((e) => '$e').where((e) => e.isNotEmpty).toList() : const [];
List<int> _ints(Object? v) => v is List ? v.map(_i).toList() : const [];

/// صف مدير حركة من `GET traffic-managers`.
class TmRow {
  const TmRow({
    required this.id,
    required this.name,
    required this.kind,
    required this.kindAr,
    required this.areaKeys,
    required this.areasText,
    required this.allowedTypes,
    required this.missingTypes,
    required this.supervisorsCount,
  });

  final int id;
  final String name;
  final String kind;
  final String kindAr;
  final List<int> areaKeys;
  final String areasText;
  final List<String> allowedTypes;
  final List<String> missingTypes;
  final int supervisorsCount;

  factory TmRow.fromJson(Map json) {
    final kind = _s(json['kind']).isEmpty ? tmKindOperations : _s(json['kind']);
    return TmRow(
      id: _i(json['id']),
      name: _s(json['name']),
      kind: kind,
      kindAr: _s(json['kindAr']).isEmpty ? tmKindAr(kind) : _s(json['kindAr']),
      areaKeys: _ints(json['managerAreaKeys']),
      areasText: _s(json['managerAreas']),
      allowedTypes: _strs(json['allowedTypes']),
      missingTypes: _strs(json['missingTypes']),
      supervisorsCount: _i(json['supervisorsCount']),
    );
  }
}

/// بيانات حساب مشرف جديد تحت مدير حركة.
class NewSupervisor {
  const NewSupervisor({
    required this.fullName,
    required this.email,
    required this.phone,
    required this.password,
    required this.type,
    this.governorateId,
    this.cityIds = const [],
    this.extraAreas = const [],
  });

  final String fullName;
  final String email;
  final String phone;
  final String password;
  final String type;
  final int? governorateId;
  final List<int> cityIds;
  final List<int> extraAreas;

  Map<String, Object?> toJson({bool allowShared = false}) => {
        'fullName': fullName,
        'email': email,
        'phone': phone,
        'password': password,
        'type': type,
        'governorateId': governorateId,
        'cityIds': cityIds,
        'extraAreas': extraAreas,
        'permissions': defaultPermissionsOf(type),
        'allowShared': allowShared,
      };
}

abstract class HeadTmKindsApi {
  static List<PlaceGovernorate>? _places;

  static Map _body(Object? body) {
    if (body is! Map) throw const FormatException('bad response');
    return body;
  }

  static String _message(Object? body) => body is Map ? _s(body['message']) : '';

  /// محافظات ومدن مصر (مرة واحدة).
  static Future<List<PlaceGovernorate>> places() async {
    final cached = _places;
    if (cached != null) return cached;
    final r = await _api.get<Object>(ApiEndpoints.egyptPlaces);
    final body = r.data;
    final rows = body is List ? body : (body is Map && body['data'] is List ? body['data'] as List : const []);
    final list = [
      for (final g in rows.whereType<Map>())
        PlaceGovernorate(_i(g['id']), _s(g['ar']), [
          if (g['cities'] is List)
            for (final c in (g['cities'] as List).whereType<Map>()) PlaceCity(_i(c['id']), _s(c['ar'])),
        ]),
    ];
    _places = list;
    return list;
  }

  static Future<List<TmRow>> managers() async {
    final r = await _api.get<Object>(ApiEndpoints.bossTrafficManagers);
    final data = _body(r.data)['data'];
    return data is List ? data.whereType<Map>().map(TmRow.fromJson).toList() : const [];
  }

  static Future<TmRow?> manager(int id) async {
    final all = await managers();
    for (final m in all) {
      if (m.id == id) return m;
    }
    return null;
  }

  /// إنشاء مدير حركة بنوعه. بيرجع (id, message).
  static Future<({int id, String message})> createManager({
    required String fullName,
    required String email,
    required String phone,
    required String password,
    required String kind,
    List<int> areaKeys = const [],
    List<String> managedTypes = const [],
  }) async {
    final r = await _api.post<Object>(ApiEndpoints.bossTrafficManagers, data: {
      'fullName': fullName,
      'email': email,
      'phoneNumber': phone,
      'password': password,
      'kind': kind,
      'areaKeys': areaKeys,
      'managedTypes': managedTypes,
    });
    final body = _body(r.data);
    final data = body['data'];
    return (id: data is Map ? _i(data['id']) : 0, message: _message(body));
  }

  static Future<String> setKind(int id, {required String kind, List<int> areaKeys = const [], List<String> managedTypes = const []}) async {
    final r = await _api.put<Object>(ApiEndpoints.bossTrafficManagerKind(id),
        data: {'kind': kind, 'areaKeys': areaKeys, 'managedTypes': managedTypes});
    return _message(r.data);
  }

  static Future<String> createSupervisor(int managerId, NewSupervisor s, {bool allowShared = false}) async {
    final r = await _api.post<Object>(ApiEndpoints.bossTrafficManagerSupervisors(managerId),
        data: s.toJson(allowShared: allowShared));
    return _message(r.data);
  }

  /// status: pending | done | all
  static Future<({List<Json> items, int pending})> addRequests(String status) async {
    final r = await _api.get<Object>(ApiEndpoints.bossAddRequests, queryParameters: {'status': status});
    final body = _body(r.data);
    final data = body['data'];
    return (
      items: data is List ? data.whereType<Map>().map((e) => Map<String, dynamic>.from(e)).toList() : <Json>[],
      pending: _i(body['pendingCount']),
    );
  }

  static Future<String> approveAddRequest(int id, NewSupervisor s, {bool allowShared = false}) async {
    final r = await _api.post<Object>(ApiEndpoints.bossAddRequestApprove(id), data: s.toJson(allowShared: allowShared));
    return _message(r.data);
  }

  /// A request that carries the supervisor's full data (from the traffic manager): approving creates the account
  /// with it as it is. [allowShared] after a shared-city warning (409).
  static Future<String> approveAddRequestAsIs(int id, {bool allowShared = false}) async {
    final r = await _api.post<Object>(ApiEndpoints.bossAddRequestApprove(id), data: {'allowShared': allowShared});
    return _message(r.data);
  }

  static Future<String> rejectAddRequest(int id, String note) async {
    final r = await _api.post<Object>(ApiEndpoints.bossAddRequestReject(id), data: {'note': note});
    return _message(r.data);
  }
}
