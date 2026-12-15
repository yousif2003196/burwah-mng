import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:barwah_app/features/admin/domain/entities/admin_subscription.dart';

/// System subscriptions, kept locally until the backend is available.
class AdminSubscriptionStore {
  static const _storageKey = 'admin_subscriptions_v1';
  static final ValueNotifier<int> revision = ValueNotifier<int>(0);

  /// No demo subscriptions: the admin adds their own.
  static final defaults = <AdminSubscription>[];
  static const _oldDemoIds = {
    'sub-apple', 'sub-maps', 'sub-hosting', 'sub-play', 'sub-gateways',
  };

  Future<List<AdminSubscription>> getAll() async {
    final preferences = await SharedPreferences.getInstance();
    final encoded = preferences.getString(_storageKey);
    if (encoded == null) {
      await saveAll(defaults);
      return List.of(defaults);
    }
    final decoded = jsonDecode(encoded);
    if (decoded is! List<dynamic>) {
      throw const FormatException('Invalid subscriptions.');
    }
    return decoded
        .whereType<Map<String, dynamic>>()
        .map(AdminSubscription.fromJson)
        // Demo subscriptions that older versions saved on the device.
        .where((item) => !_oldDemoIds.contains(item.id))
        .toList()
      ..sort((a, b) => a.renewalDate.compareTo(b.renewalDate));
  }

  Future<void> saveAll(List<AdminSubscription> items) async {
    final preferences = await SharedPreferences.getInstance();
    final saved = await preferences.setString(
        _storageKey, jsonEncode(items.map((e) => e.toJson()).toList()));
    if (!saved) throw StateError('Could not save subscriptions.');
    revision.value++;
  }

  Future<void> add(AdminSubscription item) async =>
      saveAll([...await getAll(), item]);

  Future<void> markRenewed(String id) async {
    final items = await getAll();
    final index = items.indexWhere((e) => e.id == id);
    if (index < 0) return;
    items[index] = items[index].renewed();
    await saveAll(items);
  }

  Future<void> remove(String id) async {
    final items = await getAll()
      ..removeWhere((e) => e.id == id);
    await saveAll(items);
  }
}
