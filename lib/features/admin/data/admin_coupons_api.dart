import 'package:dartz/dartz.dart';

import 'package:barwah_app/core/errors/failures.dart';
import 'package:barwah_app/core/network/json_read.dart';
import 'package:barwah_app/core/network/ops_api.dart';
import 'package:barwah_app/features/admin/data/admin_platform_api.dart';
import 'package:barwah_app/features/admin/data/admin_users_api.dart';

/// Discount coupons and free delivery (`api/Admin/coupons`, `api/Admin/free-delivery`,
/// `api/Admin/discounts/summary`). The checkout math lives on the server (DiscountRules).
///
/// Every change goes through the finance approval gate (FinanceGate): from the admin it waits for the
/// finance supervisor, from the finance supervisor it waits for the admin (`data.pendingApproval`).
/// Used by both accounts.
class AdminCouponsApi {
  AdminCouponsApi(this.api);

  final OpsApi api;
  static const _p = 'api/Admin';

  Future<AdminActionResult> _act(Future<OpsResult> Function() call) async {
    final result = await OpsApi.guard(call);
    return result.fold((f) => (ok: false, message: f.message), (r) => (ok: true, message: r.message));
  }

  /// [status]: all | active | ended.
  Future<Either<Failure, List<PlatformJson>>> coupons({String status = 'all', String q = ''}) =>
      OpsApi.guard(() async => asJsonList(await api.get('$_p/coupons', query: {'status': status, 'q': q.trim()})));

  /// {coupon, orders: [{id, customer, customerId, discount, total, status, cancelled, createdAt}]}
  Future<Either<Failure, PlatformJson>> coupon(int id) => OpsApi.guard(() async => asJson(await api.get('$_p/coupons/$id')));

  /// Server-side check of a coupon's data (duplicate code, bad values) before it goes for approval; saves nothing.
  Future<AdminActionResult> check(Map<String, Object?> body, {int? id}) =>
      _act(() => api.post(id == null ? '$_p/coupons/check' : '$_p/coupons/check?id=$id', body));

  Future<AdminActionResult> create(Map<String, Object?> body) => _act(() => api.post('$_p/coupons', body));

  Future<AdminActionResult> update(int id, Map<String, Object?> body) => _act(() => api.put('$_p/coupons/$id', body));

  /// Turns a coupon on or off (an explicit value, so what was approved is what runs).
  Future<AdminActionResult> setActive(int id, bool active) => _act(() => api.put('$_p/coupons/$id/active', {'active': active}));

  /// The approval-gate paths of the coupons screens (for the «waiting for approval» banner).
  static List<String> gatePaths(Iterable<int> ids) => [
        '$_p/coupons',
        for (final id in ids) ...['$_p/coupons/$id', '$_p/coupons/$id/active'],
      ];

  static const freeDeliveryGatePath = '$_p/free-delivery';

  /// Merchants to pick for a coupon: [{id, businessName, name, phone}] (first 30).
  Future<Either<Failure, List<PlatformJson>>> merchants(String q) =>
      OpsApi.guard(() async => asJsonList(await api.get('$_p/coupons/merchants', query: {'q': q.trim()})));

  /// Main categories: [{id, name}].
  Future<Either<Failure, List<PlatformJson>>> categories() =>
      OpsApi.guard(() async => asJsonList(await api.get('$_p/coupons/categories')));

  /// {mode: off|all|new_users, newUserOrders, minSubTotal, maxFee, fundedBy: platform|merchant}
  Future<Either<Failure, PlatformJson>> freeDelivery() => OpsApi.guard(() async => asJson(await api.get('$_p/free-delivery')));

  Future<AdminActionResult> saveFreeDelivery(Map<String, Object?> body) => _act(() => api.put('$_p/free-delivery', body));

  /// {days, coupons: {platform: {orders, amount}, merchant: {...}}, freeDelivery: {...}}
  Future<Either<Failure, PlatformJson>> summary({int days = 30}) =>
      OpsApi.guard(() async => asJson(await api.get('$_p/discounts/summary', query: {'days': days})));
}
