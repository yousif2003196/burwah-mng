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
  /// المشرف اللي ليه نطاق بيرجعله محافظات نطاقه بس (+ الإعلانات اللي ملهاش محافظة) و[scopeGovernorate] أساميها.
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
              responsibility: VipResponsibility.fromJson(g['responsibility']),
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

  /// GET api/AdPromotion/Settings/Governorates/{id}: المنشور دلوقتي، الطابور بالترتيب، والطلبات اللي لسه متراجعتش
  /// في بنر محافظة واحدة (0 = الإعلانات اللي ملهاش محافظة).
  Future<VipGovernorateDetails> loadVipGovernorateDetails(
      int governorateId) async {
    try {
      final response = await apiConsumer
          .get<Object>('$_basePath/Settings/Governorates/$governorateId');
      final body = response.data;
      final data = body is Map<String, dynamic> ? body['data'] : null;
      if (data is! Map<String, dynamic>) {
        throw const FormatException(
            'AdPromotion/Settings/Governorates: data must be an object.');
      }
      return VipGovernorateDetails.fromJson(data);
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
      queuePosition: (json['queuePosition'] as num?)?.toInt(),
      sellerUserId: (json['userId'] as num?)?.toInt(),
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
    this.responsibility = VipResponsibility.unknown,
  });

  /// 0 = الإعلانات اللي ملهاش محافظة (بتظهر للكل).
  final int governorateId;
  final String name;

  /// أماكن البنر في المحافظة دي: حدها الخاص لو [isCustom]، وإلا الحد الافتراضي.
  final int limit;
  final bool isCustom;

  /// إعلانات ظاهرة في البنر دلوقتي ومدتها شغالة.
  final int running;

  /// إعلانات اتوافق عليها واتدفع تمنها، مستنية مكان يفضى (مدتها لسه مبدأتش).
  final int waiting;

  /// طلبات ترقية لـ VIP لسه محدش وافق عليها أو رفضها.
  final int pendingRequests;

  /// مين بيستلم طلبات المحافظة دي فعلًا.
  final VipResponsibility responsibility;

  bool get isFull => limit > 0 && running >= limit;

  /// فيها حاجة محتاجة تدخل: طابور، طلبات متأخرة، أو مفيش مشرف منطقة يغطيها كلها.
  bool get needsAttention =>
      waiting > 0 || pendingRequests > 0 || responsibility.needsAttention;
}

/// مين بيستلم طلبات VIP في محافظة (نفس سلسلة التحويل: مشرف المنطقة ← المشرف العام ← مدير الحركة العام ← التنفيذي).
enum VipCoverage {
  /// مشرفين المنطقة بيغطوا كل مدن المحافظة.
  full,

  /// مشرفين المنطقة بيغطوا بعض المدن، والباقي بيروح للمشرف العام.
  partial,

  /// مفيش مشرف منطقة: المشرف العام بيستلم.
  general,

  /// مفيش حد خالص: مدير الحركة العام (وبعده التنفيذي) هو اللي بيقرر.
  none,

  /// بنر الإعلانات اللي ملهاش محافظة: كل إعلان بيروح حسب مكان صاحبه.
  owner,

  /// السيرفر مرجعش البيان ده.
  unknown;

  static VipCoverage parse(Object? value) => switch ('$value') {
        'full' => full,
        'partial' => partial,
        'general' => general,
        'none' => none,
        'owner' => owner,
        _ => unknown,
      };
}

/// نوع مشرف الإعلانات: جديد، مستعمل، أو الموحد (الاتنين).
enum VipSupervisorKind { newGoods, used, both }

class VipSupervisor {
  const VipSupervisor(
      {required this.name, required this.kind, this.cities = 0});

  final String name;
  final VipSupervisorKind kind;

  /// عدد المدن اللي بيغطيها في المحافظة دي. 0 = المحافظة كلها.
  final int cities;

  factory VipSupervisor.fromJson(Map<String, dynamic> json) => VipSupervisor(
        name: '${json['name'] ?? ''}'.trim(),
        kind: switch ('${json['role']}') {
          'Both' => VipSupervisorKind.both,
          'SupervisorUsed' => VipSupervisorKind.used,
          _ => VipSupervisorKind.newGoods,
        },
        cities: (json['cities'] as num?)?.toInt() ?? 0,
      );
}

class VipResponsibility {
  const VipResponsibility({
    required this.coverage,
    this.supervisors = const [],
    this.fallback = const [],
  });

  static const unknown = VipResponsibility(coverage: VipCoverage.unknown);

  final VipCoverage coverage;

  /// مشرفين المنطقة اللي بيغطوا المحافظة (أو جزء منها).
  final List<VipSupervisor> supervisors;

  /// المشرفين العامين اللي بيستلموا اللي مفيش له مشرف منطقة.
  final List<VipSupervisor> fallback;

  bool get needsAttention =>
      coverage == VipCoverage.partial ||
      coverage == VipCoverage.general ||
      coverage == VipCoverage.none;

  factory VipResponsibility.fromJson(Object? json) {
    if (json is! Map<String, dynamic>) return unknown;
    List<VipSupervisor> list(Object? value) => [
          for (final s in (value as List?) ?? const [])
            if (s is Map<String, dynamic>) VipSupervisor.fromJson(s),
        ];
    return VipResponsibility(
      coverage: VipCoverage.parse(json['coverage']),
      supervisors: list(json['supervisors']),
      fallback: list(json['fallback']),
    );
  }
}

/// إعلان في بنر VIP: [since] من إمتى مستني (للطابور)، و[endsAt] إمتى مدته تخلص (للمنشور).
class VipBannerAd {
  const VipBannerAd({
    required this.adId,
    required this.title,
    required this.owner,
    this.since,
    this.endsAt,
  });

  final int adId;
  final String title;
  final String owner;
  final DateTime? since;
  final DateTime? endsAt;

  factory VipBannerAd.fromJson(Map<String, dynamic> json) => VipBannerAd(
        adId: (json['adId'] as num?)?.toInt() ?? 0,
        title: '${json['title'] ?? ''}'.trim(),
        owner: '${json['owner'] ?? ''}'.trim(),
        since: _date(json['since']),
        endsAt: _date(json['endsAt']),
      );
}

class VipPendingRequest {
  const VipPendingRequest({
    required this.id,
    required this.adId,
    required this.title,
    required this.owner,
    this.createdAt,
  });

  final int id;
  final int adId;
  final String title;
  final String owner;
  final DateTime? createdAt;

  factory VipPendingRequest.fromJson(Map<String, dynamic> json) =>
      VipPendingRequest(
        id: (json['id'] as num?)?.toInt() ?? 0,
        adId: (json['adId'] as num?)?.toInt() ?? 0,
        title: '${json['title'] ?? ''}'.trim(),
        owner: '${json['owner'] ?? ''}'.trim(),
        createdAt: _date(json['createdAt']),
      );
}

/// اللي ورا أرقام كارت المحافظة: المنشور (الأقرب يخلص الأول)، الطابور بالترتيب، والطلبات (الأقدم الأول).
class VipGovernorateDetails {
  const VipGovernorateDetails({
    required this.running,
    required this.waiting,
    required this.pending,
  });

  final List<VipBannerAd> running;
  final List<VipBannerAd> waiting;
  final List<VipPendingRequest> pending;

  factory VipGovernorateDetails.fromJson(Map<String, dynamic> json) {
    List<T> list<T>(Object? value, T Function(Map<String, dynamic>) parse) => [
          for (final item in (value as List?) ?? const [])
            if (item is Map<String, dynamic>) parse(item),
        ];
    return VipGovernorateDetails(
      running: list(json['running'], VipBannerAd.fromJson),
      waiting: list(json['waiting'], VipBannerAd.fromJson),
      pending: list(json['pending'], VipPendingRequest.fromJson),
    );
  }
}

/// تاريخ من السيرفر (UTC) بتوقيت الجهاز، أو null.
DateTime? _date(Object? value) {
  if (value == null) return null;
  final raw = '$value';
  final parsed = DateTime.tryParse(
      raw.endsWith('Z') || raw.contains('+') ? raw : '${raw}Z');
  return parsed?.toLocal();
}
