
class WasalnyRequestModel {
  WasalnyRequestModel(Map<String, dynamic> j)
    : id = (j['id'] as num).toInt(),
      adId = (j['adId'] as num?)?.toInt() ?? 0,
      adTitle = '${j['adTitle'] ?? ''}',
      adPrice = (j['adPrice'] as num?)?.toDouble() ?? 0,
      imageUrl = '${j['imageUrl'] ?? ''}',
      buyerName = '${j['buyerName'] ?? ''}',
      buyerPhone = '${j['buyerPhone'] ?? ''}',
      sellerName = '${j['sellerName'] ?? ''}',
      sellerPhone = '${j['sellerPhone'] ?? ''}',
      status = '${j['status'] ?? 'underReview'}',
      reason = '${j['reason'] ?? ''}',
      createdAt = _utc(j['createdAt']) ?? DateTime.now();

  /// Server dates are UTC without a "Z".
  static DateTime? _utc(Object? raw) {
    final text = '${raw ?? ''}'.trim();
    if (text.isEmpty || text == 'null') return null;
    final hasZone = text.endsWith('Z') || RegExp(r'[+-]\d\d:?\d\d$').hasMatch(text);
    return DateTime.tryParse(hasZone ? text : '${text}Z')?.toLocal();
  }

  final int id;
  final int adId;
  final String adTitle;
  final double adPrice;
  final String imageUrl;
  final String buyerName;
  final String buyerPhone;
  final String sellerName;
  final String sellerPhone;
  final String status;
  final String reason;
  final DateTime createdAt;
}
