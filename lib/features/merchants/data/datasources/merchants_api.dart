import 'package:dio/dio.dart';

import 'package:barwah_app/core/di/injection_container.dart';
import 'package:barwah_app/core/network/api_consumer.dart';
import 'package:barwah_app/core/network/api_endpoints.dart';

/// Merchants supervisor calls on `api/supervisor/merchant`. All amounts are in
/// EGP.
class MerchantsApi {
  MerchantsApi._();

  static ApiConsumer get _api => sl<ApiConsumer>(instanceName: 'berwah');

  static Map<String, dynamic> _map(Object? body) =>
      body is Map<String, dynamic> ? body : const {};

  /// The error message returned by the server (or a generic text).
  static String messageOf(Object error) {
    if (error is DioException) {
      final data = error.response?.data;
      if (data is Map && '${data['message'] ?? ''}'.trim().isNotEmpty) {
        return '${data['message']}';
      }
    }
    return 'تعذر تنفيذ العملية، حاول مرة أخرى';
  }

  static Future<Map<String, dynamic>> stats() async {
    final r = await _api.get<Object>(ApiEndpoints.merchantStats);
    return Map<String, dynamic>.from(_map(r.data)['data'] as Map? ?? const {});
  }

  /// One page of merchants. [status]: all / pending / info / rejected /
  /// suspended / active.
  static Future<List<Map<String, dynamic>>> merchants({
    String status = 'all',
    String? search,
    int page = 1,
    int pageSize = 100,
  }) async {
    final r = await _api.get<Object>(
      ApiEndpoints.merchantList,
      queryParameters: {
        'status': status,
        if (search != null && search.trim().isNotEmpty) 'search': search.trim(),
        'page': page,
        'pageSize': pageSize,
      },
    );
    final data = _map(r.data)['data'];
    if (data is! List) return const [];
    return [
      for (final row in data)
        if (row is Map) Map<String, dynamic>.from(row),
    ];
  }

  static Future<Map<String, dynamic>> details(int id) async {
    final r = await _api.get<Object>(ApiEndpoints.merchantDetails(id));
    return Map<String, dynamic>.from(_map(r.data)['data'] as Map? ?? const {});
  }

  static Future<void> approve(int id, {String? note}) =>
      _api.post<Object>(ApiEndpoints.merchantApprove(id), data: {'note': note});

  static Future<void> reject(int id, String reason) =>
      _api.post<Object>(ApiEndpoints.merchantReject(id), data: {'reason': reason});

  static Future<void> requestInfo(int id, String note) =>
      _api.post<Object>(ApiEndpoints.merchantRequestInfo(id), data: {'reason': note});

  static Future<void> suspend(
    int id, {
    required String violationType,
    String? description,
    int? days,
  }) =>
      _api.post<Object>(
        ApiEndpoints.merchantSuspend(id),
        data: {
          'violationType': violationType,
          'violationDescription': description,
          'days': days,
        },
      );

  static Future<void> reactivate(int id, {String? note}) =>
      _api.post<Object>(ApiEndpoints.merchantReactivate(id), data: {'note': note});

  /// The current merchants supervisor's account: their data, decisions and
  /// average review time.
  static Future<Map<String, dynamic>> me() async {
    final r = await _api.get<Object>(ApiEndpoints.merchantSupervisorMe);
    return Map<String, dynamic>.from(_map(r.data)['data'] as Map? ?? const {});
  }

  static Future<void> hideProduct(int productId, String reason) =>
      _api.post<Object>(ApiEndpoints.merchantProductHide(productId), data: {'reason': reason});

  static Future<void> showProduct(int productId) =>
      _api.post<Object>(ApiEndpoints.merchantProductShow(productId), data: {});

  static Future<List<Map<String, dynamic>>> orders(int id) async {
    final r = await _api.get<Object>(ApiEndpoints.merchantOrders(id));
    final data = _map(r.data)['data'];
    return data is List ? [for (final e in data) if (e is Map) Map<String, dynamic>.from(e)] : const [];
  }

  /// The merchant's orders plus how many he cancelled after accepting, and
  /// the latest cancellations (store's and supervisors') with their reasons.
  static Future<Map<String, dynamic>> ordersPage(int id) async {
    final r = await _api.get<Object>(ApiEndpoints.merchantOrders(id));
    return Map<String, dynamic>.from(_map(r.data));
  }

  /// Cancels a running order at any stage before delivery. Returns the
  /// server's answer (message, walletRefund, cardRefundManual).
  static Future<Map<String, dynamic>> cancelOrder(int orderId, String reason) async {
    final r = await _api.post<Object>(ApiEndpoints.merchantOrderCancel(orderId), data: {'reason': reason});
    return Map<String, dynamic>.from(_map(r.data));
  }

  /// [status]: 0 = under review, 1 = done, 2 = rejected, null = all.
  static Future<List<Map<String, dynamic>>> withdrawals({int? status = 0}) async {
    final r = await _api.get<Object>(
      ApiEndpoints.merchantWithdrawals,
      queryParameters: {if (status != null) 'status': status},
    );
    final data = _map(r.data)['data'];
    return data is List ? [for (final e in data) if (e is Map) Map<String, dynamic>.from(e)] : const [];
  }

  static Future<void> recommendWithdrawal(int id, {String? note}) =>
      _api.post<Object>(ApiEndpoints.merchantWithdrawalRecommend(id), data: {'note': note});

  /// طلبات تمويل منتجات التجار. [status]: pending | needs_edit | running | ended | rejected | cancelled | all.
  /// بيرجّع الطلبات وعدّادات (pending / needs_edit / running).
  static Future<({List<Map<String, dynamic>> rows, Map<String, int> counts})> productPromotions({
    String status = 'pending',
  }) async {
    final r = await _api.get<Object>(ApiEndpoints.productPromotions, queryParameters: {'status': status});
    final body = _map(r.data);
    final data = body['data'];
    final counts = body['counts'];
    return (
      rows: data is List ? [for (final e in data) if (e is Map) Map<String, dynamic>.from(e)] : const <Map<String, dynamic>>[],
      counts: counts is Map
          ? {for (final e in counts.entries) '${e.key}': (e.value as num?)?.toInt() ?? 0}
          : const <String, int>{},
    );
  }

  /// عدد طلبات التمويل اللي مستنية قرار المشرف.
  static Future<int> productPromotionsPendingCount() async {
    final r = await _api.get<Object>(ApiEndpoints.productPromotionsPendingCount);
    return (_map(r.data)['count'] as num?)?.toInt() ?? 0;
  }

  /// [decision]: approve | reject (بسبب، والفلوس بترجع للتاجر) | request-edit (بالتعديلات المطلوبة).
  static Future<String?> decideProductPromotion(int id, String decision, {String? note}) async {
    final r = await _api.post<Object>(ApiEndpoints.productPromotionDecision(id, decision), data: {'note': note});
    final message = '${_map(r.data)['message'] ?? ''}'.trim();
    return message.isEmpty ? null : message;
  }

  static Future<List<Map<String, dynamic>>> events({int take = 100}) async {
    final r = await _api.get<Object>(ApiEndpoints.merchantEvents, queryParameters: {'take': take});
    final data = _map(r.data)['data'];
    return data is List ? [for (final e in data) if (e is Map) Map<String, dynamic>.from(e)] : const [];
  }
}
