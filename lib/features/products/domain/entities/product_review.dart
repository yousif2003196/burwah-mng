enum ProductCategory { homeAppliances, electronics, perfumesAndWatches }

enum ProductImageKind { watch, appliance, camera, phone, fragrance, tool }

enum ProductCondition { newInBox, used }

enum ProductReviewStatus { pending, approved, hidden, rejected, suspended }

class ProductReview {
  final String id;
  final String reference;
  final String titleAr;
  final String titleEn;
  final String merchantNameAr;
  final String merchantNameEn;
  final ProductCategory category;
  final ProductCondition condition;
  final ProductImageKind imageKind;
  final int photoCount;
  final int receivedMinutesAgo;
  final String priceAr;
  final String priceEn;
  final String descriptionAr;
  final String descriptionEn;
  final ProductReviewStatus status;
  final String? decisionNote;
  final bool isFeatured;
  final bool merchantNotificationRequested;
  final List<String> imageUrls;

  /// Ids and name of the real backend category (null in demo mode).
  final int? categoryId;
  final int? subCategoryId;
  final String? categoryName;

  /// Extra backend data (status, location, seller, attributes…) in display
  /// order.
  final List<MapEntry<String, String>> details;

  /// The advertiser's email and promotion plan (Free / Featured / VIP) from the
  /// backend.
  final String? sellerEmail;
  final String promotionPlan;

  /// The supervisor asked the advertiser to edit the ad, and the ad is waiting
  /// for the edit.
  final bool editRequested;

  /// مكان الإعلان وبيانات صاحبه من رد التفاصيل (null في القائمة).
  final ProductAdExtra? extra;

  /// إعلان مميز أو VIP: يُدار من تبويب ترويج المنتجات فقط.
  bool get isPromoted {
    final plan = promotionPlan.toLowerCase();
    return plan == 'featured' || plan == 'vip';
  }

  const ProductReview({
    required this.id,
    required this.reference,
    required this.titleAr,
    required this.titleEn,
    required this.merchantNameAr,
    required this.merchantNameEn,
    required this.category,
    this.condition = ProductCondition.newInBox,
    required this.imageKind,
    required this.photoCount,
    required this.receivedMinutesAgo,
    required this.priceAr,
    required this.priceEn,
    this.descriptionAr = '',
    this.descriptionEn = '',
    this.status = ProductReviewStatus.pending,
    this.decisionNote,
    this.isFeatured = false,
    this.merchantNotificationRequested = false,
    this.imageUrls = const [],
    this.categoryId,
    this.subCategoryId,
    this.categoryName,
    this.details = const [],
    this.sellerEmail,
    this.promotionPlan = 'Free',
    this.editRequested = false,
    this.extra,
  });

  ProductReview copyWith({
    ProductCategory? category,
    ProductCondition? condition,
    String? priceAr,
    String? priceEn,
    String? descriptionAr,
    String? descriptionEn,
    ProductReviewStatus? status,
    String? decisionNote,
    bool? isFeatured,
    bool? merchantNotificationRequested,
    int? categoryId,
    int? subCategoryId,
    String? categoryName,
    bool? editRequested,
  }) {
    return ProductReview(
      id: id,
      reference: reference,
      titleAr: titleAr,
      titleEn: titleEn,
      merchantNameAr: merchantNameAr,
      merchantNameEn: merchantNameEn,
      category: category ?? this.category,
      condition: condition ?? this.condition,
      imageKind: imageKind,
      photoCount: photoCount,
      receivedMinutesAgo: receivedMinutesAgo,
      priceAr: priceAr ?? this.priceAr,
      priceEn: priceEn ?? this.priceEn,
      descriptionAr: descriptionAr ?? this.descriptionAr,
      descriptionEn: descriptionEn ?? this.descriptionEn,
      status: status ?? this.status,
      decisionNote: decisionNote ?? this.decisionNote,
      isFeatured: isFeatured ?? this.isFeatured,
      merchantNotificationRequested:
          merchantNotificationRequested ?? this.merchantNotificationRequested,
      imageUrls: imageUrls,
      categoryId: categoryId ?? this.categoryId,
      subCategoryId: subCategoryId ?? this.subCategoryId,
      categoryName: categoryName ?? this.categoryName,
      details: details,
      sellerEmail: sellerEmail,
      promotionPlan: promotionPlan,
      editRequested: editRequested ?? this.editRequested,
      extra: extra,
    );
  }
}

/// تفاصيل الإعلان الكاملة اللي بترجع من api/SupervisorForAd/ad/{id}
/// (بلوك full وبلوك seller).
class ProductAdExtra {
  /// المحافظة والمدينة اللي اختارهم المعلن وهو بينشئ الإعلان.
  final String? governorate;
  final String? city;

  /// نقطة الإعلان على الخريطة (null لو المعلن مبعتهاش).
  final double? latitude;
  final double? longitude;

  final String? sellerPhone;
  final String? sellerGovernorate;
  final String? sellerCity;
  final String? sellerAddress;
  final String? sellerImageUrl;
  final double? sellerRating;
  final bool sellerVerified;
  final DateTime? sellerJoinedAt;
  final int? promotionDays;

  const ProductAdExtra({
    this.governorate,
    this.city,
    this.latitude,
    this.longitude,
    this.sellerPhone,
    this.sellerGovernorate,
    this.sellerCity,
    this.sellerAddress,
    this.sellerImageUrl,
    this.sellerRating,
    this.sellerVerified = false,
    this.sellerJoinedAt,
    this.promotionDays,
  });

  bool get hasPoint => latitude != null && longitude != null;

  String get place => [governorate, city]
      .whereType<String>()
      .where((e) => e.trim().isNotEmpty)
      .join(' • ');

  String get sellerPlace => [sellerGovernorate, sellerCity, sellerAddress]
      .whereType<String>()
      .where((e) => e.trim().isNotEmpty)
      .join('، ');
}
