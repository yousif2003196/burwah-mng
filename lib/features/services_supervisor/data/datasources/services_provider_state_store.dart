import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:barwah_app/core/auth/auth_session.dart';
import 'package:barwah_app/core/di/injection_container.dart';
import 'package:barwah_app/core/network/api_consumer.dart';
import 'package:barwah_app/core/network/api_endpoints.dart';
import 'package:barwah_app/features/services_supervisor/data/datasources/services_provider_api_data_source.dart';

class ServicesProviderState {
  final String id;
  final bool? available;
  final bool? verified;
  final bool suspended;
  final String? reason;
  final DateTime? updatedAt;

  const ServicesProviderState({
    required this.id,
    this.available,
    this.verified,
    this.suspended = false,
    this.reason,
    this.updatedAt,
  });

  ServicesProviderState copyWith({
    bool? available,
    bool? verified,
    bool? suspended,
    String? reason,
  }) =>
      ServicesProviderState(
        id: id,
        available: available ?? this.available,
        verified: verified ?? this.verified,
        suspended: suspended ?? this.suspended,
        reason: reason ?? this.reason,
        updatedAt: DateTime.now(),
      );

  Map<String, Object?> toJson() => {
        'id': id,
        'available': available,
        'verified': verified,
        'suspended': suspended,
        'reason': reason,
        'updatedAt': updatedAt?.toIso8601String(),
      };

  factory ServicesProviderState.fromJson(Map<String, dynamic> j) =>
      ServicesProviderState(
        id: j['id'] as String,
        available: j['available'] as bool?,
        verified: j['verified'] as bool?,
        suspended: (j['suspended'] as bool?) ?? false,
        reason: j['reason'] as String?,
        updatedAt: j['updatedAt'] == null
            ? null
            : DateTime.parse(j['updatedAt'] as String),
      );
}

/// Local overrides on top of the static provider catalog: temporary
/// suspension, reactivation and verification.
class ServicesProviderStateStore {
  static const _key = 'services_provider_states_v1';
  static final ValueNotifier<int> revision = ValueNotifier<int>(0);

  /// Real account: the state comes from the server with the provider data (no
  /// copy on the device).
  Future<Map<String, ServicesProviderState>> load() async {
    if (AuthSession.isSignedIn) {
      return Map.of(ServicesProviderApiDataSource.serverStates);
    }
    final prefs = await SharedPreferences.getInstance();
    final encoded = prefs.getString(_key);
    if (encoded == null) return {};
    final decoded = jsonDecode(encoded);
    if (decoded is! List<dynamic>) {
      throw const FormatException('Invalid provider states.');
    }
    return {
      for (final v in decoded)
        (v as Map<String, dynamic>)['id'] as String:
            ServicesProviderState.fromJson(v),
    };
  }

  Future<void> _save(Map<String, ServicesProviderState> all) async {
    final prefs = await SharedPreferences.getInstance();
    final ok = await prefs.setString(
      _key,
      jsonEncode(all.values.map((s) => s.toJson()).toList()),
    );
    if (!ok) throw StateError('Could not save provider states.');
    revision.value++;
  }

  /// Pushes the change to the server (real accounts only).
  Future<void> _remote(String id, Map<String, Object?> body) async {
    if (!AuthSession.isSignedIn) return;
    final providerId = int.tryParse(id.replaceAll(RegExp(r'[^0-9]'), ''));
    if (providerId == null) return;
    await sl<ApiConsumer>(instanceName: 'berwah')
        .post<Object>(ApiEndpoints.serviceProviderState(providerId), data: body);
  }

  /// After any change on the server: reload the providers and their state.
  Future<bool> _refreshFromServer() async {
    if (!AuthSession.isSignedIn) return false;
    await ServicesProviderApiDataSource.refreshCatalog();
    revision.value++;
    return true;
  }

  Future<void> suspend(String id, String reason) async {
    final clean = reason.trim();
    if (clean.length < 5) throw ArgumentError('A reason is required.');
    await _remote(id, {'suspended': true, 'reason': clean});
    if (await _refreshFromServer()) return;
    final all = await load();
    final s = all[id] ?? ServicesProviderState(id: id);
    all[id] = s.copyWith(suspended: true, available: false, reason: clean);
    await _save(all);
  }

  Future<void> reactivate(String id) async {
    await _remote(id, {'suspended': false});
    if (await _refreshFromServer()) return;
    final all = await load();
    final s = all[id] ?? ServicesProviderState(id: id);
    all[id] = s.copyWith(suspended: false, available: true);
    await _save(all);
  }

  Future<void> setVerified(String id, bool verified) async {
    await _remote(id, {'verified': verified});
    if (await _refreshFromServer()) return;
    final all = await load();
    final s = all[id] ?? ServicesProviderState(id: id);
    all[id] = s.copyWith(verified: verified);
    await _save(all);
  }
}
