import 'package:dartz/dartz.dart';

import 'package:barwah_app/core/errors/failures.dart';
import 'package:barwah_app/core/network/api_endpoints.dart';
import 'package:barwah_app/core/network/ops_api.dart';
import 'package:barwah_app/features/messaging/presentation/widgets/account_conversations/server_chat.dart';
import 'package:barwah_app/features/products_unified/data/products_models.dart';

typedef ActionResult = ({bool ok, String message});

/// عميل مشرف المنتجات الموحد: `api/ProductsSupervisor` للجديد والمستعمل مع بعض، وباقي
/// الـ endpoints الموجودة (الترويج، حذف VIP، طلبات الشراء، التصعيد، المحفظة).
class ProductsUnifiedApi {
  ProductsUnifiedApi(this.api);

  final OpsApi api;
  static const _base = 'api/ProductsSupervisor';
  static const _requests = 'api/WasalnyRequest/supervisor';
  static const _deletions = 'api/AdDeletionRequests';
  static const _offers = 'api/AdPromotionOffer';

  Future<Either<Failure, T>> _read<T>(String path, T Function(Object? data) map, {Map<String, Object?>? query}) =>
      OpsApi.guard(() async => map(await api.get(path, query: query)));

  Future<ActionResult> _act(Future<OpsResult> Function() call) async {
    final result = await OpsApi.guard(call);
    return result.fold((f) => (ok: false, message: f.message), (r) => (ok: true, message: r.message));
  }

  // ── الإعلانات ──

  Future<Either<Failure, ProductsStats>> stats() => _read('$_base/stats', (d) => ProductsStats.fromJson(asJson(d)));

  Future<Either<Failure, AdsPage>> ads({
    required ConditionFilter condition,
    required String status,
    String search = '',
    int? categoryId,
    int page = 1,
  }) =>
      _read('$_base/ads', (d) => AdsPage.fromJson(asJson(d)), query: {
        'condition': condition.key,
        'status': status,
        'search': search.trim(),
        'categoryId': categoryId,
        'page': page,
        'pageSize': 20,
      });

  Future<Either<Failure, ProductAdDetails>> ad(int id) =>
      _read('$_base/ads/$id', (d) => ProductAdDetails.fromJson(asJson(d)));

  /// [action]: approve / reject / suspend / request_edit / restore.
  Future<ActionResult> decide(int id, String action, {String reason = ''}) =>
      _act(() => api.post('$_base/ads/$id/decision', {'action': action, 'reason': reason}));

  Future<ActionResult> editAd(
    int id, {
    required String title,
    required String description,
    required double price,
    required int categoryId,
    required int subCategoryId,
  }) =>
      _act(() => api.put('$_base/ads/$id', {
            'title': title,
            'description': description,
            'price': price,
            'categoryId': categoryId,
            'subCategoryId': subCategoryId,
          }));

  Future<Either<Failure, List<NamedCount>>> categories() => _named('api/Category');

  Future<Either<Failure, List<NamedCount>>> subCategories(int categoryId) =>
      _named('api/Category/$categoryId/subcategories');

  Future<Either<Failure, List<NamedCount>>> _named(String path) => _read(
        path,
        (d) => mapList(d, (j) => (id: (j['id'] as num?)?.toInt() ?? 0, name: '${j['name'] ?? ''}'.trim(), count: 0)),
      );

  // ── الشكاوى ──

  Future<Either<Failure, ComplaintsPage>> complaints({
    required ConditionFilter condition,
    required String state,
    String kind = '',
    String search = '',
    int page = 1,
  }) =>
      _read('$_base/complaints', (d) => ComplaintsPage.fromJson(asJson(d)), query: {
        'condition': condition.key,
        'state': state,
        'kind': kind,
        'search': search.trim(),
        'page': page,
        'pageSize': 20,
      });

  Future<Either<Failure, ComplaintDetails>> complaint(String type, int id) =>
      _read('$_base/complaints/$type/$id', (d) => ComplaintDetails.fromJson(asJson(d)));

  Future<ActionResult> _complaintStep(ProductComplaint c, String step, Map<String, Object?> body) =>
      _act(() => api.post('$_base/complaints/${c.type}/${c.id}/$step', body));

  Future<ActionResult> followUp(ProductComplaint c, String note, {bool waitingCustomer = false}) =>
      _complaintStep(c, 'follow-up', {'note': note, 'waitingCustomer': waitingCustomer});

  /// [confirmMismatch]: لبلاغ المزاد بس؛ بيوقف حساب البائع ويرجع تأمين الفايز.
  Future<ActionResult> resolve(ProductComplaint c, String note, {bool confirmMismatch = false}) =>
      _complaintStep(c, 'resolve', {'note': note, 'confirmMismatch': confirmMismatch});

  Future<ActionResult> escalateComplaint(ProductComplaint c, String reason) =>
      _complaintStep(c, 'escalate', {'note': reason});

  static String complaintChatPath(ProductComplaint c) => '$_base/complaints/${c.type}/${c.id}/chat';

  // ── طلبات الشراء ──

  Future<Either<Failure, List<PurchaseRequest>>> purchases({required bool archive}) => _read(
        _requests,
        (d) => mapList(d, PurchaseRequest.fromJson),
        query: {'tab': archive ? 'archive' : 'review', 'pageSize': 200},
      );

  Future<Either<Failure, PurchaseDetails>> purchase(int id) =>
      _read('$_requests/$id', (d) => PurchaseDetails.fromJson(asJson(d)));

  /// [action]: approve / reject / freeze / reopen.
  Future<ActionResult> decidePurchase(int id, String action, {String reason = ''}) =>
      _act(() => api.post('$_requests/$id/$action', {'reason': reason}));

  Future<ActionResult> escalate({
    required String kind,
    required String refKey,
    required String title,
    required String reason,
  }) =>
      _act(() => api.post(
          ApiEndpoints.supervisorEscalations, {'kind': kind, 'refKey': refKey, 'title': title, 'reason': reason}));

  // ── الترويج ──

  Future<Either<Failure, List<VipDeletion>>> vipDeletions() =>
      _read(_deletions, (d) => mapList(d, VipDeletion.fromJson), query: {'status': 'pending'});

  Future<ActionResult> approveDeletion(int id) => _act(() => api.post('$_deletions/$id/approve', {'refund': true}));

  Future<ActionResult> rejectDeletion(int id, String note) =>
      _act(() => api.post('$_deletions/$id/reject', {'note': note}));

  Future<Either<Failure, OfferThread>> offers(String purchaseId) =>
      _read('$_offers/Purchase/$purchaseId', (d) => OfferThread.fromJson(asJson(d)));

  // ── الحساب ──

  Future<Either<Failure, ProductsOverview>> overview() =>
      _read('$_base/overview', (d) => ProductsOverview.fromJson(asJson(d)));

  Future<Either<Failure, ProductsReport>> report({
    required ConditionFilter condition,
    required String period,
    DateTime? from,
    DateTime? to,
  }) =>
      _read('$_base/reports', (d) => ProductsReport.fromJson(asJson(d)), query: {
        'condition': condition.key,
        'period': period,
        'from': _day(from),
        'to': _day(to),
      });

  static String? _day(DateTime? d) => d == null
      ? null
      : '${d.year}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';

  Future<Either<Failure, AuditPage>> audit({
    required ConditionFilter condition,
    String group = 'all',
    int page = 1,
    int pageSize = 30,
  }) =>
      _read('$_base/audit-log', (d) => AuditPage.fromJson(asJson(d)),
          query: {'condition': condition.key, 'group': group, 'page': page, 'pageSize': pageSize});

  Future<Either<Failure, List<ProductEscalation>>> escalations() =>
      _read('$_base/escalations', (d) => mapList(d, ProductEscalation.fromJson));

  Future<Either<Failure, List<WalletMove>>> walletMoves() =>
      _read('api/Wallet/Transactions', (d) => mapList(d, walletMoveFrom), query: {'limit': 20});

  /// صلاحيتي المراجعة والتعليق (بيوقفهم المدير التنفيذي).
  Future<Either<Failure, ({bool review, bool hide})>> access() => _read('api/SupervisorForAd/my-access', (d) {
        final j = asJson(d);
        return (review: j['canReviewAds'] != false, hide: j['canHideAds'] != false);
      });

  // ── المحادثات والإشعارات ──

  Future<Either<Failure, List<ServerChat>>> chats() =>
      _read('api/Chat/conversations', (d) => mapList(d, ServerChat.fromJson));

  /// الـ cursor بييجي جنب `data` مش جواها، فبنقرا الرد كله.
  Future<Either<Failure, NoticePage>> notices({String? cursor}) => OpsApi.guard(() async {
        final response = await api.apiConsumer.get<Object?>(
          'api/Notification/HistoryOfNotification',
          queryParameters: {'limit': 30, if (cursor != null) 'cursor': cursor},
        );
        final body = asJson(response.data);
        return (items: mapList(body['data'], ProductsNotice.fromJson), nextCursor: body['nextCursor'] as String?);
      });

  Future<ActionResult> changePassword({required String current, required String next, required String confirm}) =>
      _act(() => api.post(ApiEndpoints.accountChangePassword,
          {'currentPassword': current, 'newPassword': next, 'confirmPassword': confirm}));
}
