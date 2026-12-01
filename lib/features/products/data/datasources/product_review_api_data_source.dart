import 'package:dio/dio.dart';

import 'package:barwah_app/core/network/api_consumer.dart';
import 'package:barwah_app/core/network/api_endpoints.dart';
import 'package:barwah_app/features/products/data/datasources/product_category_api_data_source.dart';
import 'package:barwah_app/features/products/data/datasources/product_review_data_source.dart';
import 'package:barwah_app/features/products/data/models/product_review_model.dart';
import 'package:barwah_app/features/products/domain/entities/product_review.dart';

/// Ads review data source from the Berwah API (SupervisorForAd section).
/// - GET  api/SupervisorForAd/ads?status=Pending|Approved|Rejected|Suspended
/// - GET  api/SupervisorForAd/ad/{id} (full details: specs and quantity)
/// - POST api/SupervisorForAd/reject/{id} and hide/{id} (the reason reaches the
/// ad owner)
/// - POST api/SupervisorForAd/update-ad-status/{id} with body { "status": n }
/// Statuses: 0 pending, 1 approved, 2 rejected, 3 suspended. Editing an ad
/// stays local until the backend returns the category id.
class ProductReviewApiDataSource implements ProductReviewDataSource {
  ProductReviewApiDataSource({
    required this.apiConsumer,
    this.categories,
  });

  final ApiConsumer apiConsumer;
  final ProductCategoryApiDataSource? categories;

  static const _pageSize = 100;

  final Map<String, ProductReviewModel> _cache = {};
  final Map<String, ({int category, int sub})> _categoryIds = {};

  /// Pages loaded per status ("load more" increases it).
  final Map<String, int> _pages = {};

  /// Statuses whose last page was full (meaning older items exist on the
  /// server).
  final Map<String, bool> _hasMore = {};

  static String _statusKey(ProductReviewStatus status) => switch (status) {
        ProductReviewStatus.pending => 'Pending',
        ProductReviewStatus.approved => 'Approved',
        ProductReviewStatus.rejected => 'Rejected',
        ProductReviewStatus.suspended || ProductReviewStatus.hidden => 'Suspended',
      };

  bool hasMore(ProductReviewStatus status) => _hasMore[_statusKey(status)] ?? false;

  /// Adds a page for this status; the new list arrives with the next refresh.
  void addPage(ProductReviewStatus status) {
    final key = _statusKey(status);
    _pages[key] = (_pages[key] ?? 1) + 1;
  }

  @override
  Future<List<ProductReviewModel>> getProductReviews() async {
    final reviews = <ProductReviewModel>[];
    for (final status in const [
      'Pending',
      'Approved',
      'Rejected',
      'Suspended',
    ]) {
      final pages = _pages[status] ?? 1;
      var lastCount = 0;
      for (var page = 1; page <= pages; page++) {
        final response = await apiConsumer.get<Object>(
          ApiEndpoints.adList,
          queryParameters: {'status': status, 'page': page, 'pageSize': _pageSize},
        );
        final body = response.data;
        if (body is! Map<String, dynamic> || body['data'] is! List<dynamic>) {
          throw FormatException('ads?status=$status: data must be a list.');
        }
        final rows = body['data'] as List<dynamic>;
        lastCount = rows.length;
        for (final item in rows) {
          if (item is Map<String, dynamic>) {
            reviews.add(_fromJson(item));
            _categoryIds['${item['id']}'] = (
              category: (item['categoryId'] as num?)?.toInt() ?? 0,
              sub: (item['subCategoryId'] as num?)?.toInt() ?? 0,
            );
          }
        }
        if (lastCount < _pageSize) break;
      }
      _hasMore[status] = lastCount >= _pageSize;
    }
    _cache
      ..clear()
      ..addEntries(reviews.map((r) => MapEntry(r.id, r)));
    return List.unmodifiable(reviews);
  }

  @override
  Future<ProductReviewModel> getProductReview(String id) async {
    final adId = int.tryParse(id);
    if (adId == null) {
      throw ArgumentError.value(id, 'id', 'Must be a numeric ad id.');
    }
    final response = await apiConsumer.get<Object>(ApiEndpoints.ad(adId));
    final body = response.data;
    final data = body is Map<String, dynamic> ? body['data'] : null;
    if (data is! Map<String, dynamic>) {
      throw const FormatException('ad/{id}: data must be an object.');
    }
    // Whatever the details response lacks (category and submission time) comes
    // from the list copy.
    final review = _fromJson(data, fallback: _cache[id]);
    _cache[review.id] = review;
    if (data['categoryId'] is num) {
      _categoryIds[review.id] = (
        category: (data['categoryId'] as num).toInt(),
        sub: (data['subCategoryId'] as num?)?.toInt() ?? 0,
      );
    }
    return review;
  }

  @override
  Future<ProductReviewModel> updateProductReview(
    ProductReviewModel review,
  ) async {
    final adId = int.tryParse(review.id);
    final before = _cache[review.id];
    if (adId != null && before != null) {
      final price = _parsePrice(
        review.priceAr != before.priceAr ? review.priceAr : review.priceEn,
      );
      final description = review.descriptionAr != before.descriptionAr
          ? review.descriptionAr
          : review.descriptionEn;
      final changed = price != _parsePrice(before.priceAr) ||
          description != before.descriptionAr ||
          (review.categoryId != null &&
              review.categoryId != before.categoryId);
      var ids = _categoryIds[review.id];
      final newCategory = review.categoryId;
      if (ids != null && newCategory != null && newCategory != ids.category) {
        // Category changed: pick its first subcategory so the ad stays
        // consistent.
        final sub = await categories?.firstSubCategoryId(newCategory);
        ids = (category: newCategory, sub: sub ?? 0);
      }
      if (changed && price != null && ids != null) {
        try {
          await apiConsumer.put<Object>(
            ApiEndpoints.ad(adId),
            data: {
              'title': review.titleAr,
              'description': description,
              'price': price,
              'categoryId': ids.category,
              'subCategoryId': ids.sub,
            },
          );
        } on DioException catch (error) {
          throw ProductReviewApiFailure.from(error, 'تعذر حفظ تعديلات الإعلان.');
        }
      }
    }
    if (adId != null && review.categoryId != null) {
      _categoryIds[review.id] = (
        category: review.categoryId!,
        sub: _categoryIds[review.id]?.category == review.categoryId
            ? _categoryIds[review.id]!.sub
            : 0,
      );
    }
    _cache[review.id] = review;
    return review;
  }

  /// Parses an Arabic- or English-formatted price ("EGP 1,500.50" → 1500.5).
  static double? _parsePrice(String text) {
    const arabic = '٠١٢٣٤٥٦٧٨٩';
    final buffer = StringBuffer();
    for (final rune in text.runes) {
      final char = String.fromCharCode(rune);
      final index = arabic.indexOf(char);
      if (index >= 0) {
        buffer.write(index);
      } else if (char == '٫' || char == '.') {
        buffer.write('.');
      } else if (char.codeUnitAt(0) >= 48 && char.codeUnitAt(0) <= 57) {
        buffer.write(char);
      }
    }
    return double.tryParse(buffer.toString());
  }

  @override
  Future<ProductReviewModel> changeProductReviewStatus({
    required String id,
    required ProductReviewStatus status,
    String? decisionNote,
    bool merchantNotificationRequested = false,
  }) async {
    final adId = int.tryParse(id);
    if (adId == null) {
      throw ArgumentError.value(id, 'id', 'Must be a numeric ad id.');
    }
    final note = (decisionNote ?? '').trim();
    try {
      switch (status) {
        case ProductReviewStatus.rejected:
          await apiConsumer.post<Object>(
            ApiEndpoints.adReject(adId),
            data: {
              'rejectReason': note.isEmpty ? 'مخالف لشروط النشر' : note,
              'supervisorNotes': '',
              'allowResubmission': true,
            },
          );
        case ProductReviewStatus.suspended:
        case ProductReviewStatus.hidden:
          await apiConsumer.post<Object>(
            ApiEndpoints.adHide(adId),
            data: {
              'notificationMessage':
                  note.isEmpty ? 'تم تعليق إعلانك مؤقتًا من المراجعة.' : note,
              // السويتش في شيت الإيقاف (كان متجاهَل وبيبعت false دايمًا).
              'sendSmsNotification': merchantNotificationRequested,
            },
          );
        case ProductReviewStatus.approved:
        case ProductReviewStatus.pending:
          await apiConsumer.post<Object>(
            ApiEndpoints.adUpdateStatus(adId),
            data: {'status': _statusCode(status)},
          );
      }
    } on DioException catch (error) {
      throw ProductReviewApiFailure.from(error, 'تعذر تنفيذ القرار على الإعلان.');
    }
    final current = _cache[id];
    if (current == null) {
      throw StateError('Ad $id is not loaded.');
    }
    final updated = current.copyWith(
      status: status,
      decisionNote: decisionNote,
      merchantNotificationRequested: merchantNotificationRequested,
    );
    _cache[id] = updated;
    return updated;
  }

  static int _statusCode(ProductReviewStatus status) => switch (status) {
        ProductReviewStatus.pending => 0,
        ProductReviewStatus.approved => 1,
        ProductReviewStatus.rejected => 2,
        ProductReviewStatus.suspended => 3,
        ProductReviewStatus.hidden => 3,
      };

  static ProductReviewStatus _statusFrom(Object? value) =>
      switch ('$value'.toLowerCase()) {
        'approved' || '1' => ProductReviewStatus.approved,
        'rejected' || '2' => ProductReviewStatus.rejected,
        'suspended' || '3' => ProductReviewStatus.suspended,
        _ => ProductReviewStatus.pending,
      };

  static ProductReviewModel _fromJson(
    Map<String, dynamic> raw, {
    ProductReviewModel? fallback,
  }) {
    // رد ad/{id} بيحط المكان والكمية والمواصفات في بلوك full، وبيانات
    // البائع في بلوك seller؛ بنفردهم جنب حقول الرد عشان تتقري.
    final full = raw['full'] is Map
        ? Map<String, dynamic>.from(raw['full'] as Map)
        : const <String, dynamic>{};
    final sellerBlock = raw['seller'] is Map
        ? Map<String, dynamic>.from(raw['seller'] as Map)
        : const <String, dynamic>{};
    final json = <String, dynamic>{
      ...full,
      ...raw,
      if (raw['sellerPhone'] == null)
        'sellerPhone': sellerBlock['phone'] ?? sellerBlock['phoneNumber'],
    };
    final extra = full.isEmpty && sellerBlock.isEmpty
        ? fallback?.extra
        : _extra(full, sellerBlock);
    final id = '${json['id']}';
    final title = '${json['title'] ?? ''}'.trim();
    final seller = '${json['sellerName'] ?? ''}'.trim();
    final amount = _group((json['price'] as num?)?.toDouble() ?? 0);
    final images = <String>[
      for (final url in (json['imageUrls'] as List<dynamic>? ?? const []))
        if (url is String && url.isNotEmpty) url,
    ];
    var description = '${json['description'] ?? ''}'.trim();
    if (description.isEmpty) description = fallback?.descriptionAr ?? '';
    final details = _details(json, images.length);
    return ProductReviewModel(
      id: id,
      reference: 'AD-$id',
      titleAr: title,
      titleEn: title,
      merchantNameAr: seller,
      merchantNameEn: seller,
      category: ProductCategory.electronics,
      imageKind: ProductImageKind.phone,
      photoCount: images.length,
      receivedMinutesAgo: json['createdAt'] == null && fallback != null
          ? fallback.receivedMinutesAgo
          : _minutesAgo(json['createdAt']),
      priceAr: '$amount ج.م',
      priceEn: 'EGP $amount',
      descriptionAr: description,
      descriptionEn: description,
      status: _statusFrom(json['status']),
      imageUrls: images,
      decisionNote: (json['reviewNote'] as String?)?.trim().isEmpty ?? true
          ? null
          : (json['reviewNote'] as String).trim(),
      categoryId: (json['categoryId'] as num?)?.toInt() ?? fallback?.categoryId,
      subCategoryId:
          (json['subCategoryId'] as num?)?.toInt() ?? fallback?.subCategoryId,
      condition: '${json['condition']}'.toLowerCase() == 'used'
          ? ProductCondition.used
          : ProductCondition.newInBox,
      details: details,
      sellerEmail: _text(json['sellerEmail']) ?? fallback?.sellerEmail,
      promotionPlan:
          _text(json['promotionPlan']) ?? fallback?.promotionPlan ?? 'Free',
      categoryName: [
        _text(json['categoryName']),
        _text(json['subCategoryName']),
      ].whereType<String>().join(' • ').ifEmpty(fallback?.categoryName),
      editRequested: json['editRequested'] == true,
      extra: extra,
    );
  }

  static ProductAdExtra _extra(
    Map<String, dynamic> full,
    Map<String, dynamic> seller,
  ) {
    double? number(Object? value) =>
        value is num ? value.toDouble() : double.tryParse('${value ?? ''}');
    var lat = number(full['latitude']);
    var lng = number(full['longitude']);
    if (lat == null || lng == null || (lat == 0 && lng == 0)) {
      lat = null;
      lng = null;
    }
    final joined = DateTime.tryParse('${seller['joinedAt'] ?? ''}');
    return ProductAdExtra(
      governorate: _text(full['governorate']),
      city: _text(full['city']),
      latitude: lat,
      longitude: lng,
      sellerPhone: _text(seller['phone']) ?? _text(seller['phoneNumber']),
      sellerGovernorate: _text(seller['governorate']),
      sellerCity: _text(seller['city']),
      sellerAddress: _text(seller['address']),
      sellerImageUrl: _text(seller['imageUrl']),
      sellerRating: number(seller['rating']),
      sellerVerified: seller['isVerified'] == true,
      sellerJoinedAt: joined?.toLocal(),
      promotionDays: (full['promotionDays'] as num?)?.toInt(),
    );
  }

  static String? _text(Object? value) {
    final text = '${value ?? ''}'.trim();
    return text.isEmpty || text == 'null' ? null : text;
  }

  static List<MapEntry<String, String>> _details(
    Map<String, dynamic> json,
    int photos,
  ) {
    final result = <MapEntry<String, String>>[];
    void add(String label, Object? value) {
      final text = '${value ?? ''}'.trim();
      if (text.isNotEmpty && text != 'null') result.add(MapEntry(label, text));
    }

    final condition = '${json['condition'] ?? ''}'.toLowerCase();
    add(
      'الحالة',
      condition == 'new'
          ? 'جديد'
          : condition == 'used'
              ? 'مستعمل'
              : json['condition'],
    );
    final place = [
      '${json['governorate'] ?? ''}'.trim(),
      '${json['city'] ?? ''}'.trim(),
    ].where((e) => e.isNotEmpty).join(' - ');
    add('الموقع', place);
    add('الكمية', json['quantity']);
    if (json['isNegotiable'] != null) {
      add('قابل للتفاوض', json['isNegotiable'] == true ? 'نعم' : 'لا');
    }
    add('اسم البائع', json['sellerName']);
    add('بريد البائع', json['sellerEmail']);
    add('رقم البائع', json['sellerPhone']);
    add('عدد الصور', photos);
    final rawCreated = '${json['createdAt'] ?? ''}'.trim();
    final zoned = rawCreated.endsWith('Z') ||
        RegExp(r'[+-]\d{2}:?\d{2}$').hasMatch(rawCreated);
    final created =
        DateTime.tryParse(zoned || rawCreated.isEmpty ? rawCreated : '${rawCreated}Z');
    if (created != null) {
      final t = created.toLocal();
      add('تاريخ النشر',
          '${t.day}/${t.month}/${t.year} ${t.hour.toString().padLeft(2, '0')}:${t.minute.toString().padLeft(2, '0')}');
    }
    final specs = json['specifications'];
    if (specs is List) {
      for (final spec in specs) {
        if (spec is Map) add('${spec['key'] ?? ''}', spec['value']);
      }
    }
    return result;
  }

  static int _minutesAgo(Object? createdAt) {
    if (createdAt is! String) return 0;
    var parsed = DateTime.tryParse(createdAt);
    if (parsed == null) return 0;
    if (!parsed.isUtc) {
      parsed = DateTime.utc(parsed.year, parsed.month, parsed.day, parsed.hour,
          parsed.minute, parsed.second);
    }
    final minutes = DateTime.now().toUtc().difference(parsed).inMinutes;
    return minutes < 0 ? 0 : minutes;
  }

  static String _group(double value) {
    final whole = value.round().toString();
    final buffer = StringBuffer();
    for (var i = 0; i < whole.length; i++) {
      if (i > 0 && (whole.length - i) % 3 == 0) buffer.write(',');
      buffer.write(whole[i]);
    }
    return buffer.toString();
  }
}

/// A server rejection with its Arabic message (e.g. "review permission
/// suspended by the head of supervisors").
class ProductReviewApiFailure implements Exception {
  const ProductReviewApiFailure(this.message);
  final String message;

  factory ProductReviewApiFailure.from(DioException error, String fallback) {
    final body = error.response?.data;
    final message = body is Map ? '${body['message'] ?? ''}'.trim() : '';
    if (message.isNotEmpty) return ProductReviewApiFailure(message);
    return ProductReviewApiFailure(error.response == null
        ? 'تعذر الاتصال بالسيرفر. تأكد من الإنترنت وحاول تاني.'
        : fallback);
  }

  @override
  String toString() => message;
}

extension on String {
  String? ifEmpty(String? other) => isEmpty ? other : this;
}
