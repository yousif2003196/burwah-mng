import 'package:dartz/dartz.dart';
import 'package:dio/dio.dart';

import 'package:barwah_app/core/errors/failures.dart';
import 'package:barwah_app/core/network/json_read.dart';
import 'package:barwah_app/core/network/ops_api.dart';
import 'package:barwah_app/features/admin/data/admin_users_api.dart';

typedef PlatformJson = Map<String, dynamic>;

/// صفحة من قايمة راجعة بـ `total` جنب `data`.
typedef PlatformPage = ({List<PlatformJson> items, int total});

/// عميل شاشات «المنصة» و«المزيد» الباقية عند المدير العام (المرحلة 6):
/// - `api/Admin/platform/*`: المحافظ، الكتالوج، التقييمات، التذاكر، الشروط، الأمان، النسخ الاحتياطي.
/// - `api/Admin/executives/*`: المديرين التنفيذيين على السيرفر.
/// - endpoints موجودة قبل كده وبتقبل الأدمن: الأقسام (`api/Category/*`)، خيارات الخدمات (`api/Home/service-options`)،
///   النطاقات (`api/BossOfSupervisor/radius-settings`)، سعر التوصيل (`api/FinanceRates/delivery-pricing`).
/// بيتعمل محليًا بـ `AdminPlatformApi(sl<OpsApi>())` (مش متسجل في DI).
class AdminPlatformApi {
  AdminPlatformApi(this.api);

  final OpsApi api;
  static const _p = 'api/Admin/platform';
  static const _ex = 'api/Admin/executives';

  Future<Either<Failure, PlatformPage>> _page(String path, Map<String, Object?> query) => OpsApi.guard(() async {
        final response = await api.apiConsumer.get<Object?>(path,
            queryParameters: Map.of(query)..removeWhere((_, v) => v == null || v == ''));
        final body = asJson(response.data);
        return (items: asJsonList(body['data']), total: body.integer('total'));
      });

  Future<Either<Failure, PlatformJson>> _obj(String path, [Map<String, Object?>? query]) =>
      OpsApi.guard(() async => asJson(await api.get(path, query: query)));

  Future<Either<Failure, List<PlatformJson>>> _list(String path, [Map<String, Object?>? query]) =>
      OpsApi.guard(() async => asJsonList(await api.get(path, query: query)));

  Future<AdminActionResult> _act(Future<OpsResult> Function() call) async {
    final result = await OpsApi.guard(call);
    return result.fold((f) => (ok: false, message: f.message), (r) => (ok: true, message: r.message));
  }

  // ───────────────────────── المحافظ ─────────────────────────

  /// {merchants, couriers, frozen, merchantsBalance, couriersBalance, customersBalance,
  ///  pendingWithdrawals, pendingWithdrawalsAmount, pendingTopUps, pendingTopUpsAmount}
  Future<Either<Failure, PlatformJson>> walletsSummary() => _obj('$_p/wallets/summary');

  /// [type]: merchants | couriers | customers | all. [status]: all | active | frozen.
  /// [sort]: balance | recent | newest | name.
  Future<Either<Failure, PlatformPage>> wallets({
    String type = 'merchants',
    String status = 'all',
    String q = '',
    String sort = 'balance',
    int page = 1,
  }) =>
      _page('$_p/wallets', {'type': type, 'status': status, 'q': q.trim(), 'sort': sort, 'page': page, 'pageSize': 50});

  /// {minWithdrawalAmount, withdrawalFeeFixed, maxCashLimitForDelivery}
  Future<Either<Failure, PlatformJson>> walletSettings() => _obj('$_p/wallet-settings');

  Future<AdminActionResult> saveWalletSettings({num? minWithdrawal, num? withdrawalFee, num? courierCashCap}) =>
      _act(() => api.put('$_p/wallet-settings', {
            'minWithdrawalAmount': minWithdrawal,
            'withdrawalFeeFixed': withdrawalFee,
            'maxCashLimitForDelivery': courierCashCap,
          }));

  Future<AdminActionResult> freezeAccount(int id, String reason) =>
      _act(() => api.post('$_p/accounts/$id/freeze', {'reason': reason}));

  Future<AdminActionResult> unfreezeAccount(int id) => _act(() => api.post('$_p/accounts/$id/unfreeze'));

  /// {paymob: {configured, missing: [key names], baseUrl}}: card payments link on the server.
  Future<Either<Failure, PlatformJson>> paymentsStatus() => _obj('$_p/payments/status');

  /// حساب التطبيق اللي المناديب بيودعوا فيه العهدة: {bankName, accountName, iban, configured}.
  /// الأدمن العام بس هو اللي بيشوفه ويغيّره.
  Future<Either<Failure, PlatformJson>> custodyAccount() => _obj('$_p/custody-account');

  Future<AdminActionResult> saveCustodyAccount({required String bankName, required String accountName, required String iban}) =>
      _act(() => api.put('$_p/custody-account', {'bankName': bankName.trim(), 'accountName': accountName.trim(), 'iban': iban}));

  /// لينكات التواصل اللي بتظهر في «تابعنا» في تطبيق اليوزر:
  /// {facebookUrl, tiktokUrl, whatsappNumber, whatsappUrl}. الفاضي = لسه متحطش.
  Future<Either<Failure, PlatformJson>> socialLinks() => _obj('$_p/social-links');

  /// الفاضي بيشيل اللينك. الواتساب: رقم (01xxxxxxxxx أو بالكود الدولي) أو لينك wa.me.
  Future<AdminActionResult> saveSocialLinks({required String facebookUrl, required String tiktokUrl, required String whatsappNumber}) =>
      _act(() => api.put('$_p/social-links', {
            'facebookUrl': facebookUrl.trim(),
            'tiktokUrl': tiktokUrl.trim(),
            'whatsappNumber': whatsappNumber.trim(),
          }));

  /// Frozen accounts (no staff) with the last recorded freeze: who, when and why.
  /// [type]: all | customers | merchants | couriers.
  Future<Either<Failure, PlatformPage>> frozenAccounts({String type = 'all', String q = '', int page = 1}) =>
      _page('$_p/accounts/frozen', {'type': type, 'q': q.trim(), 'page': page, 'pageSize': 50});

  // ───────────────────────── الكتالوج ─────────────────────────

  /// [{id, name, type, ads, subCategories: [{id, name, ads, options}]}]
  Future<Either<Failure, List<PlatformJson>>> catalog() => _list('$_p/catalog');

  /// كل خيارات الخدمة حتى الموقوفة: [{id, name, sortOrder, isActive, vehicleType}]
  Future<Either<Failure, List<PlatformJson>>> serviceOptions(int subCategoryId) =>
      _list('$_p/service-options/$subCategoryId');

  /// [type]: 1 Standard · 2 Restaurant · 3 Grocery · 4 Services · 5 HomeFood (الـ endpoint بياخد form).
  Future<AdminActionResult> createCategory(String name, int type) =>
      _act(() => api.post('api/Category/Createcategory', _form({'Name': name, 'CategoryType': '$type'})));

  Future<AdminActionResult> updateCategory(int id, String name, int type) =>
      _act(() => api.put('api/Category/Updatecategory/$id', _form({'Name': name, 'CategoryType': '$type'})));

  Future<AdminActionResult> deleteCategory(int id) => _act(() => api.delete('api/Category/Deletecategory/$id'));

  Future<AdminActionResult> createSubCategory(int categoryId, String name) =>
      _act(() => api.post('api/Category/CreateSubcategory', {'name': name, 'categoryId': categoryId}));

  Future<AdminActionResult> updateSubCategory(int id, int categoryId, String name) =>
      _act(() => api.put('api/Category/UpdateSubcategory/$id', {'name': name, 'categoryId': categoryId}));

  Future<AdminActionResult> deleteSubCategory(int id) => _act(() => api.delete('api/Category/Deletesubcategory/$id'));

  Future<AdminActionResult> createServiceOption(int subCategoryId, String name, {int sortOrder = 0}) =>
      _act(() => api.post('api/Home/service-options',
          {'serviceId': subCategoryId, 'name': name, 'sortOrder': sortOrder, 'isActive': true}));

  Future<AdminActionResult> updateServiceOption(int id, String name, {required int sortOrder, required bool isActive}) =>
      _act(() => api.put('api/Home/service-options/$id', {'name': name, 'sortOrder': sortOrder, 'isActive': isActive}));

  Future<AdminActionResult> deleteServiceOption(int id) => _act(() => api.delete('api/Home/service-options/$id'));

  // ───────────────────────── تصنيفات السوق العام ─────────────────────────

  static const _gm = 'api/GeneralMarketCategories';

  /// [{id, name, sortOrder, isOther, merchants, products, canDelete}]. «أخرى» آخر واحد (id 0) وثابت.
  Future<Either<Failure, List<PlatformJson>>> marketCategories() => _list('$_gm/admin');

  Future<AdminActionResult> createMarketCategory(String name) => _act(() => api.post(_gm, {'name': name.trim()}));

  /// تعديل الاسم مسموح حتى لو فيه تجار (السيرفر بينقلهم للاسم الجديد).
  Future<AdminActionResult> updateMarketCategory(int id, {String? name, int? sortOrder}) =>
      _act(() => api.put('$_gm/$id', {'name': name?.trim(), 'sortOrder': sortOrder}));

  /// السيرفر بيرفض لو التصنيف فيه تجار.
  Future<AdminActionResult> deleteMarketCategory(int id) => _act(() => api.delete('$_gm/$id'));

  /// Dio بيبعت الـ Map كـ JSON، والـ endpoints دي `[FromForm]`، فبنبعت FormData.
  static Object _form(Map<String, String> fields) => FormData.fromMap(fields);

  // ───────────────────────── التقييمات ─────────────────────────

  Future<Either<Failure, PlatformJson>> reviewsSummary() => _obj('$_p/reviews/summary');

  /// [kind]: store | ad. [rating]: low | all.
  Future<Either<Failure, PlatformPage>> reviews({String kind = 'store', String rating = 'all', String q = '', int page = 1}) =>
      _page('$_p/reviews', {'kind': kind, 'rating': rating, 'q': q.trim(), 'page': page, 'pageSize': 50});

  Future<AdminActionResult> deleteReview(String kind, int id, String reason) =>
      _act(() => api.post('$_p/reviews/$kind/$id/delete', {'reason': reason}));

  // ───────────────────────── التذاكر ─────────────────────────

  Future<Either<Failure, PlatformJson>> ticketsSummary() => _obj('$_p/tickets/summary');

  /// [status]: open | closed | all. [category]: NewProducts ... أو فاضي. [level]: 0/1/2 أو null.
  Future<Either<Failure, PlatformPage>> tickets({String status = 'open', String? category, int? level, String q = '', int page = 1}) =>
      _page('$_p/tickets', {'status': status, 'category': category, 'level': level, 'q': q.trim(), 'page': page, 'pageSize': 50});

  /// `history` بييجي جنب `data`.
  Future<Either<Failure, ({PlatformJson row, List<PlatformJson> history})>> ticket(int id) => OpsApi.guard(() async {
        final response = await api.apiConsumer.get<Object?>('$_p/tickets/$id');
        final body = asJson(response.data);
        return (row: asJson(body['data']), history: asJsonList(body['history']));
      });

  Future<AdminActionResult> replyTicket(int id, String message) =>
      _act(() => api.post('$_p/tickets/$id/reply', {'message': message}));

  Future<AdminActionResult> closeTicket(int id, String resolution) =>
      _act(() => api.post('$_p/tickets/$id/close', {'resolution': resolution}));

  Future<AdminActionResult> routeTicket(int id, {String? category, int level = 0, int? priority, String note = ''}) =>
      _act(() => api.post('$_p/tickets/$id/route', {'category': category, 'level': level, 'priority': priority, 'note': note}));

  // ───────────────────────── الشروط والسياسات ─────────────────────────

  /// [{key, title, body, updatedAt, updatedBy}]
  Future<Either<Failure, List<PlatformJson>>> content() => _list('$_p/content');

  Future<AdminActionResult> saveContent(String key, String body) => _act(() => api.put('$_p/content/$key', {'body': body}));

  // ───────────────────────── الأمان والنسخ الاحتياطي ─────────────────────────

  Future<Either<Failure, PlatformJson>> securitySummary() => _obj('$_p/security/summary');

  Future<Either<Failure, List<PlatformJson>>> throttles({bool locked = false, String q = ''}) =>
      _list('$_p/security/throttles', {'locked': locked, 'q': q.trim()});

  Future<AdminActionResult> unlockThrottle(String key) => _act(() => api.post('$_p/security/throttles/unlock', {'key': key}));

  /// `configured` and `directory` (where the .bak files go on the database server) come next to `data`.
  Future<Either<Failure, ({bool configured, String directory, List<PlatformJson> items})>> backups() => OpsApi.guard(() async {
        final response = await api.apiConsumer.get<Object?>('$_p/backups');
        final body = asJson(response.data);
        return (configured: body.flag('configured'), directory: body.str('directory'), items: asJsonList(body['data']));
      });

  Future<AdminActionResult> runBackup() => _act(() => api.post('$_p/backups'));

  // ───────────────────────── التوصيل (endpoints موجودة) ─────────────────────────

  /// النطاقات وسعر التوصيل الحالي + القيم الأصلية (`defaults`) + آخر تعديلات.
  Future<Either<Failure, PlatformJson>> radiusSettings() => _obj('api/BossOfSupervisor/radius-settings');

  Future<AdminActionResult> saveRadius({double? storeKm, double? courierKm, double? bicycleKm}) =>
      _act(() => api.put('api/BossOfSupervisor/radius-settings',
          {'storeServiceRadiusKm': storeKm, 'courierMaxTripKm': courierKm, 'bicycleMaxTripKm': bicycleKm}));

  Future<AdminActionResult> saveDeliveryPricing({num? baseFee, double? freeKm, num? perExtraKm}) =>
      _act(() => api.put('api/FinanceRates/delivery-pricing',
          {'baseDeliveryFee': baseFee, 'deliveryFreeDistanceKm': freeKm, 'deliveryPricePerExtraKm': perExtraKm}));

  // ───────────────────────── المديرين التنفيذيين ─────────────────────────

  /// `summary` {total, active, suspended, pendingTotal, pendingOver24h, oldestPendingSince} بييجي جنب `data`.
  Future<Either<Failure, ({PlatformJson summary, List<PlatformJson> items})>> executives({String status = 'all', String q = ''}) =>
      OpsApi.guard(() async {
        final response = await api.apiConsumer.get<Object?>(_ex,
            queryParameters: {'status': status, if (q.trim().isNotEmpty) 'q': q.trim()});
        final body = asJson(response.data);
        return (summary: asJson(body['summary']), items: asJsonList(body['data']));
      });

  Future<Either<Failure, ({PlatformJson row, List<PlatformJson> activity})>> executive(int id) => OpsApi.guard(() async {
        final response = await api.apiConsumer.get<Object?>('$_ex/$id');
        final body = asJson(response.data);
        return (row: asJson(body['data']), activity: asJsonList(body['activity']));
      });

  /// متابعة شغل مدير تنفيذي (`GET api/Admin/executives/{id}/work`): إجراءاته، قراراته،
  /// اللي رفعه لك ولسه مستني، والمعلّق عند الإدارة التنفيذية كلها.
  Future<Either<Failure, PlatformJson>> executiveWork(int id) => OpsApi.guard(() async {
        final response = await api.apiConsumer.get<Object?>('$_ex/$id/work');
        return asJson(asJson(response.data)['data']);
      });

  Future<AdminActionResult> createExecutive({
    required String fullName,
    required String email,
    required String phone,
    required String password,
    String governorate = '',
    String city = '',
  }) =>
      _act(() => api.post(_ex, {
            'fullName': fullName,
            'email': email,
            'phone': phone,
            'password': password,
            'governorate': governorate,
            'city': city,
          }));

  Future<AdminActionResult> updateExecutive(int id,
          {required String fullName, required String email, required String phone, String governorate = '', String city = ''}) =>
      _act(() => api.put('$_ex/$id',
          {'fullName': fullName, 'email': email, 'phone': phone, 'governorate': governorate, 'city': city}));

  Future<AdminActionResult> suspendExecutive(int id, String reason) =>
      _act(() => api.post('$_ex/$id/suspend', {'reason': reason}));

  Future<AdminActionResult> reactivateExecutive(int id) => _act(() => api.post('$_ex/$id/reactivate'));

  Future<AdminActionResult> resetExecutivePassword(int id, String password) =>
      _act(() => api.post('$_ex/$id/reset-password', {'password': password}));

  Future<AdminActionResult> endExecutiveSessions(int id) => _act(() => api.post('$_ex/$id/end-sessions'));

  Future<AdminActionResult> deleteExecutive(int id, String reason) =>
      _act(() => api.post('$_ex/$id/delete', {'reason': reason}));
}
