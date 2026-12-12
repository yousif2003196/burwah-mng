import 'package:dio/dio.dart';

import 'package:barwah_app/core/network/api_consumer.dart';
import 'package:barwah_app/core/realtime/realtime_hub.dart';
import 'package:barwah_app/features/products/domain/entities/product_promotion_request.dart';

/// Ad promotion requests (Featured / VIP) from the backend.
/// - GET  api/AdPromotion/All
/// - POST api/AdPromotion/{id}/Approve
/// - POST api/AdPromotion/{id}/Reject بجسم { "reason": "..." }
/// - POST api/AdPromotion/{id}/Suspend بجسم { "reason", "refund" }
///
/// مفيش endpoint لإعادة تفعيل ترويج موقوف أو منتهي.
/// رسائل الخطأ بترجع برسالة السيرفر نفسها (عربي) لو موجودة.
class ProductPromotionApiDataSource {
  ProductPromotionApiDataSource({required this.apiConsumer});

  final ApiConsumer apiConsumer;

  static const _basePath = 'api/AdPromotion';

  Future<List<ProductPromotionRequest>> load() async {
    final response = await apiConsumer.get<Object>('$_basePath/All');
    final body = response.data;
    if (body is! Map<String, dynamic> || body['data'] is! List<dynamic>) {
      throw const FormatException('AdPromotion/All: data must be a list.');
    }
    final requests = <ProductPromotionRequest>[
      for (final item in body['data'] as List<dynamic>)
        if (item is Map<String, dynamic>) _fromJson(item),
    ];
    return List.unmodifiable(requests);
  }

  /// حد إعلانات VIP والعدد الإجمالي وتفصيل كل محافظة (GET api/AdPromotion/Settings).
  ///
  /// [limit] هو الحد الافتراضي؛ كل محافظة ليها حدها في [VipGovernorateCount.limit].
  /// المشرف اللي ليه نطاق بيرجعله محافظته بس (+ الإعلانات اللي ملهاش محافظة) و[scopeGovernorate] اسمها.
  Future<
      ({
        int limit,
        int running,
        int waiting,
        int pendingRequests,
        bool canEdit,
        String? scopeGovernorate,
        List<VipGovernorateCount> governorates,
      })> loadVipSettings() async {
    final response = await apiConsumer.get<Object>('$_basePath/Settings');
    final body = response.data;
    final data = body is Map<String, dynamic> ? body['data'] : null;
    if (data is! Map<String, dynamic>) {
      throw const FormatException('AdPromotion/Settings: data must be an object.');
    }
    final fallback = (data['maxVipAds'] as num?)?.toInt() ?? 0;
    final scope = '${data['scopeGovernorate'] ?? ''}'.trim();
    return (
      limit: fallback,
      running: (data['running'] as num?)?.toInt() ?? 0,
      waiting: (data['waiting'] as num?)?.toInt() ?? 0,
      pendingRequests: (data['pendingRequests'] as num?)?.toInt() ?? 0,
      canEdit: data['canEdit'] == true,
      scopeGovernorate: scope.isEmpty || scope == 'null' ? null : scope,
      governorates: [
        for (final g in (data['governorates'] as List?) ?? const [])
          if (g is Map<String, dynamic>)
            VipGovernorateCount(
              governorateId: (g['governorateId'] as num?)?.toInt() ?? 0,
              name: '${g['governorate'] ?? ''}'.trim(),
              limit: (g['limit'] as num?)?.toInt() ?? fallback,
              isCustom: g['isCustom'] == true,
              running: (g['running'] as num?)?.toInt() ?? 0,
              waiting: (g['waiting'] as num?)?.toInt() ?? 0,
              pendingRequests: (g['pendingRequests'] as num?)?.toInt() ?? 0,
              supervisors: [
                for (final s in (g['supervisors'] as List?) ?? const [])
                  if (s is Map<String, dynamic>)
                    (
                      name: '${s['name'] ?? ''}'.trim(),
                      used: s['role'] == 'SupervisorUsed',
                    ),
              ],
            ),
      ],
    );
  }

  /// حد بنر VIP لمحافظة واحدة (0 = الإعلانات اللي ملهاش محافظة). [limit] = null يرجّعها للحد الافتراضي.
  /// PUT api/AdPromotion/Settings/Governorates/{id} — المدير التنفيذي بس. بيرجّع عدد الإعلانات اللي دخلت البنر.
  Future<int> saveGovernorateVipLimit(int governorateId, int? limit) async {
    try {
      final response = await apiConsumer.put<Object>(
        '$_basePath/Settings/Governorates/$governorateId',
        data: {'maxVipAds': limit},
      );
      final body = response.data;
      final data = body is Map<String, dynamic> ? body['data'] : null;
      return data is Map<String, dynamic> ? (data['started'] as num?)?.toInt() ?? 0 : 0;
    } on DioException catch (error) {
      throw StateError(messageOf(error));
    }
  }

  Future<void> saveVipLimit(int limit) async {
    try {
      await apiConsumer.put<Object>('$_basePath/Settings', data: {'maxVipAds': limit});
    } on DioException catch (error) {
      throw StateError(messageOf(error));
    }
  }

  Future<void> approve(String id) => _post('$_basePath/$id/Approve');

  Future<void> reject(String id, {String? reason}) => _post(
        '$_basePath/$id/Reject',
        data: {'reason': (reason ?? '').trim()},
      );

  /// POST api/AdPromotion/{id}/Suspend: stops an active package and returns the
  /// amount refunded to the wallet.
  Future<double> suspend(String id, {required String reason, required bool refund}) async {
    try {
      final response = await apiConsumer.post<Object>(
        '$_basePath/$id/Suspend',
        data: {'reason': reason.trim(), 'refund': refund},
      );
      final body = response.data;
      return body is Map<String, dynamic>
          ? (body['refunded'] as num?)?.toDouble() ?? 0
          : 0;
    } on DioException catch (error) {
      throw StateError(messageOf(error));
    }
  }

  /// POST api/AdPromotionOffer/Purchase/{id}: the supervisor proposes a new
  /// duration and total price.
  Future<void> sendOffer(String purchaseId,
      {required int days, required double price, String? note}) async {
    await _postWithMessage('api/AdPromotionOffer/Purchase/$purchaseId',
        {'days': days, 'price': price, 'note': (note ?? '').trim()});
  }

  /// POST api/AdPromotionOffer/{offerId}/Supervisor: accept/reject the
  /// customer's counter-offer.
  Future<void> answerCounter(String offerId, {required bool accept}) async {
    await _postWithMessage('api/AdPromotionOffer/$offerId/Supervisor',
        {'action': accept ? 'accept' : 'reject'});
  }

  Future<void> _postWithMessage(String path, Object data) async {
    try {
      await apiConsumer.post<Object>(path, data: data);
    } on DioException catch (error) {
      throw StateError(messageOf(error));
    }
  }

  static ProductPromotionOffer? _offerFrom(Object? raw) {
    if (raw is! Map<String, dynamic>) return null;
    return ProductPromotionOffer(
      id: '${raw['id']}',
      fromUser: '${raw['side']}' == 'User',
      status: '${raw['status']}',
      days: (raw['days'] as num?)?.toInt() ?? 0,
      price: (raw['price'] as num?)?.toDouble() ?? 0,
      note: (raw['note'] as String?)?.trim().isEmpty ?? true ? null : raw['note'] as String,
      round: (raw['round'] as num?)?.toInt() ?? 0,
      expiresAt: DateTime.tryParse('${raw['expiresAt']}')?.toLocal(),
    );
  }

  Future<void> _post(String path, {Object? data}) async {
    try {
      await apiConsumer.post<Object>(path, data: data ?? const {});
    } on DioException catch (error) {
      throw StateError(messageOf(error));
    }
  }

  /// رسالة السيرفر لو موجودة، وإلا رسالة عربية مفهومة حسب نوع الخطأ.
  static String messageOf(DioException error) {
    final body = error.response?.data;
    final message =
        body is Map ? '${body['message'] ?? body['title'] ?? ''}'.trim() : '';
    if (message.isNotEmpty && message != 'null') return message;
    final status = error.response?.statusCode;
    if (status == null) return 'تعذر الاتصال بالسيرفر. تأكد من الإنترنت وحاول تاني.';
    if (status == 404) return 'الطلب ده اتراجع قبل كده أو مش موجود.';
    if (status == 403) return 'مش مسموح لك بالإجراء ده.';
    return 'تعذر تنفيذ الطلب ($status).';
  }

  static ProductPromotionRequest _fromJson(Map<String, dynamic> json) {
    final plan = '${json['plan'] ?? ''}'.toLowerCase();
    final isVip = plan == 'vip';
    final title = '${json['adTitle'] ?? ''}'.trim();
    final seller = '${json['userName'] ?? ''}'.trim();
    final method = '${json['paymentMethod'] ?? ''}';
    final reference = '${json['paymentReference'] ?? ''}'.trim();
    return ProductPromotionRequest(
      id: '${json['id']}',
      adReference: 'AD-${json['advertismentId']}',
      productNameAr: title,
      productNameEn: title,
      merchantNameAr: seller.isEmpty ? 'مستخدم' : seller,
      merchantNameEn: seller.isEmpty ? 'User' : seller,
      packageKey: isVip ? 'premium' : 'featured',
      durationDays: (json['days'] as num?)?.toInt() ?? (isVip ? 5 : 2),
      offer: _offerFrom(json['offer']),
      price: (json['amount'] as num?)?.round() ?? 0,
      exactAmount: (json['amount'] as num?)?.toDouble(),
      paymentMethod: method.isEmpty || method == 'null' ? null : method,
      paymentReference: reference.isEmpty || reference == 'null' ? null : reference,
      requestedAt: DateTime.tryParse('${json['createdAt']}')?.toLocal() ??
          DateTime.now(),
      // مفيش تأكيد دفع من المالية في السيرفر؛ الحقل ده بيتحكم في اسم زرار
      // القبول بس. شيت "حالة الدفع" بيعرض الطريقة والمرجع الحقيقيين.
      paymentConfirmedByFinance: true,
      status: _statusFrom(json),
      adWaiting: json['adWaiting'] == true,
      adPendingReview: json['adPendingReview'] == true,
      governorate: () {
        final g = '${json['governorate'] ?? ''}'.trim();
        return g.isEmpty || g == 'null' ? null : g;
      }(),
      vipRunningHere: (json['vipRunningHere'] as num?)?.toInt(),
      vipWaitingHere: (json['vipWaitingHere'] as num?)?.toInt(),
      vipLimitHere: (json['vipLimitHere'] as num?)?.toInt(),
      used: '${json['condition']}' == 'Used',
      adImage: '${json['adImage'] ?? ''}',
      adPrice: (json['adPrice'] as num?)?.toDouble(),
      adCity: '${json['adCity'] ?? ''}'.trim(),
      adCategory: '${json['categoryName'] ?? ''}'.trim(),
      sellerPhone: '${json['userPhone'] ?? ''}'.trim(),
      endsAt: RealtimeHub.parseServerDate(json['endsAt'])?.toLocal(),
      paymentNote: [
        _methodLabel(method),
        if (reference.isNotEmpty) reference,
      ].join(' • '),
    );
  }

  /// قبل كده أي حالة غير Approved/Rejected كانت بتتحسب "قيد المراجعة"، فالترويج
  /// الموقوف أو المنتهي كان بيرجع يظهر بزرار قبول.
  static ProductPromotionStatus _statusFrom(Map<String, dynamic> json) {
    final raw = '${json['status'] ?? ''}'.trim().toLowerCase();
    switch (raw) {
      case 'rejected' || '2':
        return ProductPromotionStatus.rejected;
      case 'suspended' || 'cancelled' || 'canceled' || '3':
        return ProductPromotionStatus.suspended;
      case 'expired' || 'ended' || 'finished' || '4':
        return ProductPromotionStatus.expired;
      case 'approved' || 'active' || '1':
        final ends = DateTime.tryParse(
            '${json['endsAt'] ?? json['endDate'] ?? json['expiresAt'] ?? ''}');
        return ends != null && ends.isBefore(DateTime.now())
            ? ProductPromotionStatus.expired
            : ProductPromotionStatus.active;
      case 'pending' || '0' || '':
        return ProductPromotionStatus.pending;
      default:
        // حالة جديدة مش معروفة: منعرضهاش كطلب جديد عشان محدش يقبلها بالغلط.
        return ProductPromotionStatus.expired;
    }
  }

  static String _methodLabel(String method) => switch (method) {
        'Card' => 'بطاقة',
        'EWallet' => 'محفظة إلكترونية',
        'InstaPay' => 'إنستا باي',
        'Wallet' => 'من رصيد المحفظة',
        _ => method,
      };
}

/// بنر VIP لمحافظة واحدة: المعروض، والمقبول المستني مكان، وطلبات VIP لسه مستنية قرار المشرف.
class VipGovernorateCount {
  const VipGovernorateCount({
    this.governorateId = 0,
    required this.name,
    this.limit = 0,
    this.isCustom = false,
    required this.running,
    required this.waiting,
    required this.pendingRequests,
    this.supervisors = const [],
  });

  /// 0 = الإعلانات اللي ملهاش محافظة (بتظهر للكل).
  final int governorateId;
  final String name;

  /// أماكن البنر في المحافظة دي: حدها الخاص لو [isCustom]، وإلا الحد الافتراضي.
  final int limit;
  final bool isCustom;
  final int running;
  final int waiting;
  final int pendingRequests;

  /// مشرفين الإعلانات اللي نطاقهم المحافظة دي (used = مشرف وصلني).
  final List<({String name, bool used})> supervisors;

  bool get isFull => limit > 0 && running >= limit;
}
