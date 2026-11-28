import 'package:dio/dio.dart';
import 'package:barwah_app/core/di/injection_container.dart';
import 'package:barwah_app/core/network/api_consumer.dart';
import 'package:barwah_app/core/network/api_endpoints.dart';
import 'package:barwah_app/features/merchants/data/models/merchant_product_item.dart';

ApiConsumer get merchantProductsBerwahApi => sl<ApiConsumer>(instanceName: 'berwah');

String merchantProductsServerMessage(Object error, String fallback) {
  if (error is DioException) {
    final body = error.response?.data;
    final message = body is Map ? '${body['message'] ?? ''}'.trim() : '';
    if (message.isNotEmpty) return message;
  }
  return fallback;
}

abstract class MerchantProductsApi {
  static Future<int> pendingCount() async {
    final r = await merchantProductsBerwahApi.get<Object>(ApiEndpoints.merchantProductsPendingCount);
    final body = r.data;
    return body is Map ? merchantJsonInt(body['count']) : 0;
  }

  static Future<({List<MerchantProductItem> items, int total, ProductCounts counts})> list({
    required String status,
    String? search,
    int? merchantId,
    int page = 1,
    int pageSize = 30,
  }) async {
    final r = await merchantProductsBerwahApi.get<Object>(
      ApiEndpoints.merchantProducts,
      queryParameters: {
        'status': status,
        if (search != null && search.trim().isNotEmpty) 'q': search.trim(),
        if (merchantId != null) 'merchantId': merchantId,
        'page': page,
        'pageSize': pageSize,
      },
    );
    final body = r.data;
    if (body is! Map) throw const FormatException('bad products');
    final data = body['data'];
    final c = body['counts'] is Map ? body['counts'] as Map : const {};
    return (
      items: data is List ? data.whereType<Map>().map(MerchantProductItem.fromJson).toList() : <MerchantProductItem>[],
      total: merchantJsonInt(body['total']),
      counts: (
        pending: merchantJsonInt(c['pending']),
        approved: merchantJsonInt(c['approved']),
        rejected: merchantJsonInt(c['rejected']),
        suspended: merchantJsonInt(c['suspended']),
      ),
    );
  }

  static Future<Map<String, dynamic>> details(int id) async {
    final r = await merchantProductsBerwahApi.get<Object>(ApiEndpoints.merchantProduct(id));
    final body = r.data;
    final data = body is Map ? body['data'] : null;
    if (data is! Map) throw const FormatException('bad product');
    return Map<String, dynamic>.from(data);
  }

  /// [decision]: approve | reject | suspend | reopen.
  static Future<String> decide(int id, String decision, {String? reason}) async {
    final r = await merchantProductsBerwahApi.post<Object>(
      ApiEndpoints.merchantProductDecision(id, decision),
      data: {if (reason != null) 'reason': reason},
    );
    final body = r.data;
    return body is Map ? '${body['message'] ?? ''}' : '';
  }
}
