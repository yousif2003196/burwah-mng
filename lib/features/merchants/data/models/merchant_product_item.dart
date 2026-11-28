import 'package:barwah_app/core/realtime/realtime_hub.dart';

String? merchantJsonString(Object? v) {
  final t = '${v ?? ''}'.trim();
  return t.isEmpty || t == 'null' ? null : t;
}

double merchantJsonDouble(Object? v) => v is num ? v.toDouble() : double.tryParse('${v ?? ''}') ?? 0;

int merchantJsonInt(Object? v) => v is int ? v : int.tryParse('${v ?? ''}') ?? 0;

DateTime? merchantJsonDate(Object? raw) {
  final t = merchantJsonString(raw);
  if (t == null) return null;
  final zoned = t.endsWith('Z') || RegExp(r'[+-]\d\d:?\d\d$').hasMatch(t);
  return DateTime.tryParse(zoned ? t : '${t}Z')?.toLocal();
}

/// Image URL: when the server returns a relative path, the server address is
/// prepended.
String? merchantProductImageUrl(Object? raw) {
  final url = merchantJsonString(raw);
  if (url == null) return null;
  if (url.startsWith('http')) return url;
  final base = RealtimeHub.instance.baseUrl.replaceAll(RegExp(r'/+$'), '');
  if (base.isEmpty || base == 'null') return url;
  return url.startsWith('/') ? '$base$url' : '$base/$url';
}

/// A merchant product in the review list.
class MerchantProductItem {
  final int id;
  final String name;
  final double price;
  final double? originalPrice;
  final int stock;
  final String? imageUrl;
  final String? section;
  final int merchantId;
  final String merchantName;

  /// pending | approved | rejected | suspended
  final String status;
  final String? reason;
  final bool visible;
  final DateTime? submittedAt;
  final DateTime? reviewedAt;

  const MerchantProductItem({
    required this.id,
    required this.name,
    required this.price,
    this.originalPrice,
    this.stock = 0,
    this.imageUrl,
    this.section,
    required this.merchantId,
    required this.merchantName,
    required this.status,
    this.reason,
    this.visible = false,
    this.submittedAt,
    this.reviewedAt,
  });

  factory MerchantProductItem.fromJson(Map json) => MerchantProductItem(
        id: merchantJsonInt(json['id']),
        name: merchantJsonString(json['name']) ?? '—',
        price: merchantJsonDouble(json['price']),
        originalPrice: json['originalPrice'] == null ? null : merchantJsonDouble(json['originalPrice']),
        stock: merchantJsonInt(json['stock']),
        imageUrl: merchantProductImageUrl(json['imageUrl']),
        section: merchantJsonString(json['section']),
        merchantId: merchantJsonInt(json['merchantId']),
        merchantName: merchantJsonString(json['merchantName']) ?? '—',
        status: merchantJsonString(json['reviewStatus']) ?? 'pending',
        reason: merchantJsonString(json['reviewReason']),
        visible: json['visible'] == true,
        submittedAt: merchantJsonDate(json['submittedAt']),
        reviewedAt: merchantJsonDate(json['reviewedAt']),
      );
}

typedef ProductCounts = ({int pending, int approved, int rejected, int suspended});
