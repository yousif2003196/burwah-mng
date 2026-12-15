import 'package:dartz/dartz.dart';

import 'package:barwah_app/core/errors/failures.dart';
import 'package:barwah_app/core/network/api_endpoints.dart';
import 'package:barwah_app/core/network/json_read.dart';
import 'package:barwah_app/core/network/ops_api.dart';
import 'package:barwah_app/core/state/paged_cubit.dart';

typedef AdminActionResult = ({bool ok, String message});

/// أرقام مستخدمين التطبيق (`api/Admin/users/stats`).
class AdminUsersStats {
  final int total;
  final int active;
  final int frozen;
  final int deleted;
  final int customers;
  final int merchants;
  final int couriers;
  final int providers;
  final int staff;
  final int newToday;
  final int new7Days;
  final int new30Days;
  final int cashBlocked;

  const AdminUsersStats({
    this.total = 0,
    this.active = 0,
    this.frozen = 0,
    this.deleted = 0,
    this.customers = 0,
    this.merchants = 0,
    this.couriers = 0,
    this.providers = 0,
    this.staff = 0,
    this.newToday = 0,
    this.new7Days = 0,
    this.new30Days = 0,
    this.cashBlocked = 0,
  });

  factory AdminUsersStats.fromJson(Map<String, dynamic> j) => AdminUsersStats(
        total: j.integer('total'),
        active: j.integer('active'),
        frozen: j.integer('frozen'),
        deleted: j.integer('deleted'),
        customers: j.integer('customers'),
        merchants: j.integer('merchants'),
        couriers: j.integer('couriers'),
        providers: j.integer('providers'),
        staff: j.integer('staff'),
        newToday: j.integer('newToday'),
        new7Days: j.integer('new7Days'),
        new30Days: j.integer('new30Days'),
        cashBlocked: j.integer('cashBlocked'),
      );
}

/// صف في قايمة المستخدمين.
class AdminUserRow {
  final int id;
  final String name;
  final String businessName;
  final String phone;
  final String email;
  final String governorate;
  final String city;

  /// customer | merchant | courier | staff | admin ...
  final String type;
  final String typeName;
  final String role;
  final bool frozen;
  final bool deleted;
  final bool verified;
  final bool serviceProvider;
  final bool cashBlocked;
  final String imageUrl;
  final DateTime? createdAt;

  const AdminUserRow({
    required this.id,
    this.name = '',
    this.businessName = '',
    this.phone = '',
    this.email = '',
    this.governorate = '',
    this.city = '',
    this.type = '',
    this.typeName = '',
    this.role = '',
    this.frozen = false,
    this.deleted = false,
    this.verified = false,
    this.serviceProvider = false,
    this.cashBlocked = false,
    this.imageUrl = '',
    this.createdAt,
  });

  String get displayName => name.isNotEmpty ? name : (businessName.isNotEmpty ? businessName : '#$id');

  factory AdminUserRow.fromJson(Map<String, dynamic> j) => AdminUserRow(
        id: j.integer('id'),
        name: j.str('name'),
        businessName: j.str('businessName'),
        phone: j.str('phone'),
        email: j.str('email'),
        governorate: j.str('governorate'),
        city: j.str('city'),
        type: j.str('type'),
        typeName: j.str('typeName'),
        role: j.str('role'),
        frozen: j.flag('frozen'),
        deleted: j.flag('deleted'),
        verified: j.flag('verified'),
        serviceProvider: j.flag('serviceProvider'),
        cashBlocked: j.flag('cashBlocked'),
        imageUrl: j.str('imageUrl'),
        createdAt: j.date('createdAt'),
      );
}

class AdminUsersPage implements PageData<AdminUsersPage> {
  final List<AdminUserRow> items;
  @override
  final int total;

  const AdminUsersPage({this.items = const [], this.total = 0});

  @override
  int get loaded => items.length;

  @override
  AdminUsersPage append(AdminUsersPage next) => AdminUsersPage(items: [...items, ...next.items], total: next.total);
}

/// رسالة اتبعتت من الأدمن لمستخدم.
class AdminUserMessage {
  final int id;
  final String subject;
  final String message;
  final DateTime? createdAt;

  const AdminUserMessage({required this.id, this.subject = '', this.message = '', this.createdAt});

  factory AdminUserMessage.fromJson(Map<String, dynamic> j) => AdminUserMessage(
        id: j.integer('id'),
        subject: j.str('subject'),
        message: j.str('message'),
        createdAt: j.date('createdAt'),
      );
}

/// عميل `api/Admin/users` (المرحلة 2 في الباك إند): العدد والقايمة والتفاصيل والرسايل.
class AdminUsersApi {
  AdminUsersApi(this.api);

  final OpsApi api;
  static const _base = 'api/Admin/users';

  Future<Either<Failure, AdminUsersStats>> stats() =>
      OpsApi.guard(() async => AdminUsersStats.fromJson(asJson(await api.get('$_base/stats'))));

  /// [type]: all | customers | merchants | couriers | providers | staff.
  /// [status]: active | frozen | deleted | all. `total` بييجي جنب `data` فبنقرا الرد كله.
  Future<Either<Failure, AdminUsersPage>> list({
    String q = '',
    String type = 'all',
    String status = 'active',
    String sort = 'newest',
    int page = 1,
    int pageSize = 20,
  }) =>
      OpsApi.guard(() async {
        final query = <String, Object?>{
          'q': q.trim(),
          'type': type,
          'status': status,
          'sort': sort,
          'page': page,
          'pageSize': pageSize,
        }..removeWhere((_, v) => v == null || v == '');
        final response = await api.apiConsumer.get<Object?>(_base, queryParameters: query);
        final body = asJson(response.data);
        return AdminUsersPage(
          items: asJsonList(body['data']).map(AdminUserRow.fromJson).toList(),
          total: body.integer('total'),
        );
      });

  /// التفاصيل الكاملة بالشكل اللي راجع من السيرفر (البيانات، الأدوار، التاجر/المندوب، الكاش، المحفظة، النشاط).
  Future<Either<Failure, Map<String, dynamic>>> details(int id) =>
      OpsApi.guard(() async => asJson(await api.get('$_base/$id')));

  Future<Either<Failure, List<AdminUserMessage>>> messages(int userId) => OpsApi.guard(() async =>
      asJsonList(await api.get('$_base/messages', query: {'userId': userId, 'take': 20}))
          .map(AdminUserMessage.fromJson)
          .toList());

  /// إشعار حقيقي (push) للمستخدم وبيتسجل في السجل الرقابي.
  Future<AdminActionResult> message(int id, {required String title, required String message}) =>
      _act(() => api.post('$_base/$id/message', {'title': title, 'message': message}));

  /// حذف حساب عميل / تاجر / مندوب (`POST api/Admin/users/{id}/delete`): بيتقفل ومبيدخلش تاني،
  /// وإيميله ورقمه بيتحرروا. السيرفر بيرفض لو عليه طلبات شغالة أو كاش مع مندوب.
  Future<AdminActionResult> delete(int id, String reason) =>
      _act(() => api.post('$_base/$id/delete', {'reason': reason.trim()}));

  /// مين متصل من الإدارة (`GET api/Admin/users/presence`):
  /// {total, online, groups: {executives|managers|supervisors|finance|support: {total, online}}, checkedAt, rows: [...]}.
  Future<Either<Failure, Map<String, dynamic>>> presence() =>
      OpsApi.guard(() async => asJson(await api.get('$_base/presence')));

  Future<AdminActionResult> unblockCash(int id) => _act(() => api.post(ApiEndpoints.adminCashUnblock(id)));

  Future<AdminActionResult> _act(Future<OpsResult> Function() call) async {
    final result = await OpsApi.guard(call);
    return result.fold((f) => (ok: false, message: f.message), (r) => (ok: true, message: r.message));
  }
}
