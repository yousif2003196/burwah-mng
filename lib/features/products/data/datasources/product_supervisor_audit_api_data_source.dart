import 'package:flutter/foundation.dart';

import 'package:barwah_app/core/auth/auth_session.dart';
import 'package:barwah_app/core/network/api_consumer.dart';
import 'package:barwah_app/core/network/api_endpoints.dart';
import 'package:barwah_app/features/products/data/datasources/product_supervisor_audit_data_source.dart';
import 'package:barwah_app/features/products/domain/entities/product_supervisor_audit_entry.dart';

/// The oversight log: events the server records itself (ad decisions,
/// promotions, complaint closures) are read from `GET
/// api/SupervisorForAd/audit-log` with the supervisor's name and reason. Wallet
/// and profile events are sent to the server with `POST` after they succeed,
/// and the other local events (complaint follow-up, messages…) stay in [local].
class ProductSupervisorAuditApiDataSource
    implements ProductSupervisorAuditDataSource {
  ProductSupervisorAuditApiDataSource({
    required this.apiConsumer,
    required this.local,
  });

  final ApiConsumer apiConsumer;
  final ProductSupervisorAuditDataSource local;

  /// The server records these itself, so they aren't recorded locally again.
  static const _serverLogged = {
    'product_approved',
    'product_rejected',
    'product_suspended',
    'product_hidden',
    'product_details_updated',
    'promotion_approved',
    'promotion_rejected',
    'promotion_suspended',
    // Resolving and archiving close the ticket, and the server records
    // "complaint_closed".
    'complaint_resolved',
    'complaint_archived',
  };

  /// Events that only happen in the app: sent to the server so they show for
  /// the admin and the head.
  static const _clientPosted = {
    'wallet_withdrawal_requested',
    'profile_field_availability_changed',
    'profile_urgent_notifications_changed',
  };

  @override
  Future<List<ProductSupervisorAuditEntry>> getEntries() async {
    final localEntries = await local.getEntries();
    if (!AuthSession.isSignedIn) return localEntries;
    final remote = await _loadRemote();
    return [
      ...localEntries.where(
        (e) =>
            !_serverLogged.contains(e.actionKey) &&
            !_clientPosted.contains(e.actionKey),
      ),
      ...remote,
    ];
  }

  @override
  Future<void> saveEntry(ProductSupervisorAuditEntry entry) async {
    if (!AuthSession.isSignedIn) return local.saveEntry(entry);
    if (_serverLogged.contains(entry.actionKey)) return;
    if (_clientPosted.contains(entry.actionKey)) {
      try {
        await apiConsumer.post<Object>(
          ApiEndpoints.adAuditLog,
          data: {
            'actionKey': entry.actionKey,
            'subject': entry.subject,
            'details': entry.details,
          },
        );
        return;
      } on Object catch (error) {
        // If the server isn't available, save it locally instead of losing it.
        debugPrint('Audit post failed, saved locally: $error');
      }
    }
    await local.saveEntry(entry);
  }

  Future<List<ProductSupervisorAuditEntry>> _loadRemote() => fetch(apiConsumer);

  /// Reads the log from the server. [mine] = the current supervisor's actions
  /// only.
  static Future<List<ProductSupervisorAuditEntry>> fetch(
    ApiConsumer apiConsumer, {
    bool mine = false,
    int pageSize = 100,
    String path = ApiEndpoints.adAuditLog,
  }) async {
    final response = await apiConsumer.get<Object>(
      path,
      queryParameters: {'page': 1, 'pageSize': pageSize, if (mine) 'mine': true},
    );
    final body = response.data;
    final data = body is Map<String, dynamic> ? body['data'] : null;
    if (data is! List) return const [];
    return [
      for (final item in data)
        if (item is Map<String, dynamic>) _entry(item),
    ];
  }

  static ProductSupervisorAuditEntry _entry(Map<String, dynamic> json) {
    final label = '${json['actionType'] ?? ''}';
    var key = '${json['actionKey'] ?? ''}'.trim();
    if (key.isEmpty) {
      key = label.contains('اعتماد')
          ? 'product_approved'
          : label.contains('رفض')
              ? 'product_rejected'
              : label.contains('تعليق')
                  ? 'product_suspended'
                  : 'product_returned';
    }
    final number = '${json['adNumber'] ?? ''}';
    final reason = '${json['reason'] ?? ''}'.trim();
    final supervisor = '${json['supervisorName'] ?? ''}'.trim();
    return ProductSupervisorAuditEntry(
      id: 'remote_${key}_${json['id']}',
      actionKey: key,
      subject: '$number ${json['title'] ?? ''}'.trim(),
      details: [
        if (supervisor.isNotEmpty) 'المشرف: $supervisor',
        if (reason.isNotEmpty) 'السبب: $reason',
      ].join(' • '),
      occurredAt: DateTime.tryParse('${json['at'] ?? ''}')?.toLocal() ??
          DateTime.now(),
    );
  }
}
