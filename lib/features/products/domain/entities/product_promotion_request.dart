import 'package:flutter/foundation.dart';

enum ProductPromotionStatus { pending, active, rejected, expired, suspended }

/// A duration/price offer on a package (from the supervisor, or a customer
/// counter-offer).
@immutable
class ProductPromotionOffer {
  final String id;
  final bool fromUser;
  final String status; // Pending / Accepted / Rejected / Superseded / Expired
  final int days;
  final double price;
  final String? note;
  final int round;
  final DateTime? expiresAt;

  const ProductPromotionOffer({
    required this.id,
    required this.fromUser,
    required this.status,
    required this.days,
    required this.price,
    this.note,
    this.round = 0,
    this.expiresAt,
  });

  bool get isPending => status == 'Pending';
}

@immutable
class ProductPromotionRequest {
  final String id;
  final String adReference;
  final String productNameAr;
  final String productNameEn;
  final String merchantNameAr;
  final String merchantNameEn;
  final String packageKey;
  final int durationDays;
  final int price;
  final DateTime requestedAt;
  final bool paymentConfirmedByFinance;
  final bool financeReviewPending;
  final ProductPromotionStatus status;
  final String? decisionNote;

  /// Payment method and reference as entered by the customer (from the
  /// backend).
  final String? paymentNote;

  /// A published VIP ad waiting for a free slot in the VIP banner (its duration
  /// hasn't started yet).
  final bool adWaiting;

  /// مكان الإعلان في طابور VIP بتاع محافظته (1 = اللي عليه الدور)، لو [adWaiting].
  final int? queuePosition;

  /// رقم حساب صاحب الإعلان (اللي طلب الترويج).
  final int? sellerUserId;

  /// الإعلان نفسه لسه مستني المراجعة: قبول الترويج بينشره كمان.
  final bool adPendingReview;

  /// The latest duration/price offer on this request, if any.
  final ProductPromotionOffer? offer;

  /// المبلغ بالظبط من السيرفر ([price] متقرّب لرقم صحيح للعرض القديم).
  final double? exactAmount;

  /// طريقة الدفع كما رجعت من السيرفر: Wallet / Card / EWallet / InstaPay.
  final String? paymentMethod;

  /// مرجع الدفع اللي كتبه العميل (رقم عملية إنستا باي مثلًا).
  final String? paymentReference;

  /// محافظة الإعلان؛ كل محافظة ليها بنر VIP بحد خاص بيها.
  final String? governorate;

  /// لطلبات VIP: عدد الـVIP المعروض والمنتظر في محافظة الإعلان دلوقتي.
  final int? vipRunningHere;
  final int? vipWaitingHere;

  /// لطلبات VIP: عدد أماكن بنر VIP في محافظة الإعلان (حدها الخاص أو الافتراضي).
  final int? vipLimitHere;

  /// إعلان مستعمل (غير كده جديد).
  final bool used;

  /// بيانات الإعلان نفسه للعرض في الكارت.
  final String adImage;
  final double? adPrice;
  final String adCity;
  final String adCategory;
  final String sellerPhone;

  /// نهاية الباقة الشغالة.
  final DateTime? endsAt;

  int? get adId => int.tryParse(adReference.replaceFirst('AD-', ''));

  double get amount => exactAmount ?? price.toDouble();

  /// "149.5" أو "150" من غير أصفار زيادة.
  String get amountText => amount == amount.roundToDouble()
      ? amount.toStringAsFixed(0)
      : amount.toStringAsFixed(2);

  /// الدفع من رصيد المحفظة بيتخصم تلقائيًا، غير كده المشرف لازم يراجع المرجع.
  bool get paidFromWallet => (paymentMethod ?? '').toLowerCase() == 'wallet';

  const ProductPromotionRequest({
    required this.id,
    required this.adReference,
    required this.productNameAr,
    required this.productNameEn,
    required this.merchantNameAr,
    required this.merchantNameEn,
    required this.packageKey,
    required this.durationDays,
    required this.price,
    required this.requestedAt,
    this.paymentConfirmedByFinance = false,
    this.financeReviewPending = false,
    this.status = ProductPromotionStatus.pending,
    this.decisionNote,
    this.paymentNote,
    this.adWaiting = false,
    this.queuePosition,
    this.sellerUserId,
    this.adPendingReview = false,
    this.offer,
    this.exactAmount,
    this.paymentMethod,
    this.paymentReference,
    this.governorate,
    this.vipRunningHere,
    this.vipWaitingHere,
    this.vipLimitHere,
    this.used = false,
    this.adImage = '',
    this.adPrice,
    this.adCity = '',
    this.adCategory = '',
    this.sellerPhone = '',
    this.endsAt,
  });

  ProductPromotionRequest copyWith({
    ProductPromotionStatus? status,
    String? decisionNote,
    bool? paymentConfirmedByFinance,
    bool? financeReviewPending,
  }) {
    return ProductPromotionRequest(
      id: id,
      adReference: adReference,
      productNameAr: productNameAr,
      productNameEn: productNameEn,
      merchantNameAr: merchantNameAr,
      merchantNameEn: merchantNameEn,
      packageKey: packageKey,
      durationDays: durationDays,
      price: price,
      requestedAt: requestedAt,
      paymentConfirmedByFinance:
          paymentConfirmedByFinance ?? this.paymentConfirmedByFinance,
      financeReviewPending: financeReviewPending ?? this.financeReviewPending,
      status: status ?? this.status,
      decisionNote: decisionNote ?? this.decisionNote,
      paymentNote: paymentNote,
      adWaiting: adWaiting,
      queuePosition: queuePosition,
      sellerUserId: sellerUserId,
      adPendingReview: adPendingReview,
      offer: offer,
      exactAmount: exactAmount,
      paymentMethod: paymentMethod,
      paymentReference: paymentReference,
      governorate: governorate,
      vipRunningHere: vipRunningHere,
      vipWaitingHere: vipWaitingHere,
      vipLimitHere: vipLimitHere,
      used: used,
      adImage: adImage,
      adPrice: adPrice,
      adCity: adCity,
      adCategory: adCategory,
      sellerPhone: sellerPhone,
      endsAt: endsAt,
    );
  }

  Map<String, Object?> toJson() => {
        'id': id,
        'adReference': adReference,
        'productNameAr': productNameAr,
        'productNameEn': productNameEn,
        'merchantNameAr': merchantNameAr,
        'merchantNameEn': merchantNameEn,
        'packageKey': packageKey,
        'durationDays': durationDays,
        'price': price,
        'requestedAt': requestedAt.toIso8601String(),
        'paymentConfirmedByFinance': paymentConfirmedByFinance,
        'financeReviewPending': financeReviewPending,
        'status': status.name,
        'decisionNote': decisionNote,
        'paymentNote': paymentNote,
      };

  factory ProductPromotionRequest.fromJson(Map<String, dynamic> json) {
    final statusName = _requiredString(json, 'status');
    return ProductPromotionRequest(
      id: _requiredString(json, 'id'),
      adReference: _requiredString(json, 'adReference'),
      productNameAr: _requiredString(json, 'productNameAr'),
      productNameEn: _requiredString(json, 'productNameEn'),
      merchantNameAr: _requiredString(json, 'merchantNameAr'),
      merchantNameEn: _requiredString(json, 'merchantNameEn'),
      packageKey: _requiredString(json, 'packageKey'),
      durationDays: _requiredInt(json, 'durationDays'),
      price: _requiredInt(json, 'price'),
      requestedAt: DateTime.parse(_requiredString(json, 'requestedAt')),
      paymentConfirmedByFinance:
          _optionalBool(json, 'paymentConfirmedByFinance'),
      financeReviewPending: _optionalBool(json, 'financeReviewPending'),
      status: ProductPromotionStatus.values.byName(statusName),
      decisionNote: _optionalString(json, 'decisionNote'),
      paymentNote: _optionalString(json, 'paymentNote'),
    );
  }

  static String _requiredString(Map<String, dynamic> json, String key) {
    final value = json[key];
    if (value is! String || value.isEmpty) {
      throw FormatException(
          'Promotion field "$key" must be a non-empty string.');
    }
    return value;
  }

  static String? _optionalString(Map<String, dynamic> json, String key) {
    final value = json[key];
    if (value == null) return null;
    if (value is! String) {
      throw FormatException('Promotion field "$key" must be a string.');
    }
    return value;
  }

  static int _requiredInt(Map<String, dynamic> json, String key) {
    final value = json[key];
    if (value is! int) {
      throw FormatException('Promotion field "$key" must be an integer.');
    }
    return value;
  }

  static bool _optionalBool(Map<String, dynamic> json, String key) {
    final value = json[key];
    if (value == null) return false;
    if (value is! bool) {
      throw FormatException('Promotion field "$key" must be a boolean.');
    }
    return value;
  }
}
