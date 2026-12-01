import 'package:flutter/material.dart';

import 'package:barwah_app/features/services_supervisor/data/datasources/services_provider_state_store.dart';

import 'package:barwah_app/core/di/injection_container.dart';
import 'package:barwah_app/core/network/api_consumer.dart';
import 'package:barwah_app/core/network/api_endpoints.dart';
import 'package:barwah_app/features/services_supervisor/data/datasources/service_provider_catalog.dart';
import 'package:barwah_app/features/services_supervisor/domain/entities/service_kind.dart';
import 'package:barwah_app/features/services_supervisor/domain/entities/service_provider.dart';

/// Real service providers from `api/SupervisorForSR/providers-directory`, and
/// reassignment via `reassign/{id}`.
class ServicesProviderApiDataSource {
  ServicesProviderApiDataSource._();

  /// Each provider's state (suspension/verification and the suspension reason)
  /// as on the server, after the last load.
  static final Map<String, ServicesProviderState> serverStates = {};

  static ServiceProviderCategory _categoryFor(String trade) {
    if (trade.contains('كهرب')) return ServiceProviderCategory.electrical;
    if (trade.contains('نقل') || trade.contains('أثاث') || trade.contains('توصيل')) {
      return ServiceProviderCategory.moving;
    }
    if (trade.contains('سباك')) return ServiceProviderCategory.plumbing;
    return ServiceProviderCategory.maintenance;
  }

  static IconData _iconFor(ServiceProviderCategory c) => switch (c) {
        ServiceProviderCategory.electrical => Icons.electrical_services_outlined,
        ServiceProviderCategory.moving => Icons.local_shipping_outlined,
        ServiceProviderCategory.plumbing => Icons.plumbing_outlined,
        ServiceProviderCategory.maintenance => Icons.build_circle_outlined,
      };

  /// آخر تحميل فشل (السيرفر واقع أو مفيش نت).
  static bool lastLoadFailed = false;

  static List<String> _strings(Object? v) => v is List
      ? [for (final x in v) if ('$x'.trim().isNotEmpty) '$x'.trim()]
      : const [];

  static ServiceProvider _fromJson(Map<String, dynamic> j) {
    final services = _strings(j['services']);
    final business = '${j['businessType'] ?? ''}'.trim();
    final trade = business.isNotEmpty ? business : services.join('، ');
    final name = '${j['fullName'] ?? ''}'.trim();
    final category = _categoryFor(trade);
    final city = '${j['location'] ?? ''}';
    final rating = (j['rating'] as num?)?.toDouble() ?? 0;
    final kinds = _strings(j['serviceKinds']);
    return ServiceProvider(
      id: 'PRO-${j['id']}',
      nameAr: name,
      nameEn: name,
      tradeAr: trade,
      tradeEn: trade,
      cityAr: city,
      cityEn: city,
      taskCount: '${j['completedTasksCount'] ?? 0}',
      rating: rating.toStringAsFixed(1),
      completionRate: '—',
      responseTime: '—',
      phone: '${j['phone'] ?? ''}',
      category: category,
      icon: kinds.isNotEmpty
          ? serviceKindFromKey(kinds.first).icon
          : _iconFor(category),
      available: j['isAvailable'] != false,
      verified: j['isVerified'] == true,
      featured: false,
      featureAr: trade,
      featureEn: trade,
      services: services,
      serviceKinds: kinds,
      suspended: j['isSuspended'] == true,
    );
  }

  /// يحمّل مقدمي الخدمات الحقيقيين. بيرجع false لو التحميل فشل.
  static Future<bool> refreshCatalog() async {
    try {
      final api = sl<ApiConsumer>(instanceName: 'berwah');
      final response =
          await api.get<Object>(ApiEndpoints.serviceProvidersDirectory);
      final body = response.data;
      final data = body is Map ? body['data'] : null;
      if (data is! List) {
        serviceProviders.clear();
        lastLoadFailed = true;
        return false;
      }
      final list = [
        for (final item in data)
          if (item is Map<String, dynamic>) _fromJson(item),
      ];
      serviceProviders
        ..clear()
        ..addAll(list);
      serverStates
        ..clear()
        ..addAll({
          for (final item in data)
            if (item is Map<String, dynamic>)
              'PRO-${item['id']}': ServicesProviderState(
                id: 'PRO-${item['id']}',
                available: item['isAvailable'] != false,
                verified: item['isVerified'] == true,
                suspended: item['isSuspended'] == true,
                reason: (item['suspendReason'] as String?)?.trim(),
              ),
        });
      lastLoadFailed = false;
      return true;
    } catch (error) {
      debugPrint('Providers directory load failed: $error');
      serviceProviders.clear();
      lastLoadFailed = true;
      return false;
    }
  }

  static int idOf(String providerId) =>
      int.tryParse(providerId.replaceAll(RegExp(r'[^0-9]'), '')) ?? 0;

  static Future<void> reassign({
    required int requestId,
    required String providerId,
    String reason = '',
  }) async {
    final api = sl<ApiConsumer>(instanceName: 'berwah');
    await api.post<Object>(ApiEndpoints.serviceReassign(requestId), data: {
      'newProviderId': idOf(providerId),
      'reassignmentReason': reason,
      'sendInstantNotification': true,
    });
  }
}
