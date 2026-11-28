import 'dart:math';

import 'package:shared_preferences/shared_preferences.dart';

/// A stable per-device id sent in the `X-Device-Id` header for session
/// tracking.
/// Generated once (UUID v4 from a secure random source) and kept in
/// SharedPreferences until the app data is cleared.
class DeviceIdStore {
  static const _key = 'device_id_v1';
  static final _uuidV4 = RegExp(
    r'^[0-9a-f]{8}-[0-9a-f]{4}-4[0-9a-f]{3}-[89ab][0-9a-f]{3}-[0-9a-f]{12}$',
  );

  Future<String>? _deviceId;

  Future<String> read() {
    final cached = _deviceId;
    if (cached != null) return cached;
    final loading = _loadOrCreate();
    _deviceId = loading;
    // If reading or saving fails, allow a retry on the next request.
    loading.then<void>((_) {}, onError: (Object error) {
      _deviceId = null;
    });
    return loading;
  }

  Future<String> _loadOrCreate() async {
    final prefs = await SharedPreferences.getInstance();
    final stored = prefs.getString(_key);
    if (stored != null && _uuidV4.hasMatch(stored)) return stored;

    final created = _generateUuidV4();
    if (!await prefs.setString(_key, created)) {
      throw StateError('Could not save the device id.');
    }
    return created;
  }

  /// UUID v4 per RFC 4122.
  static String _generateUuidV4() {
    final random = Random.secure();
    final bytes = List<int>.generate(16, (_) => random.nextInt(256));
    bytes[6] = (bytes[6] & 0x0f) | 0x40; // version 4
    bytes[8] = (bytes[8] & 0x3f) | 0x80; // RFC 4122 variant
    final hex = bytes.map((b) => b.toRadixString(16).padLeft(2, '0')).join();
    return '${hex.substring(0, 8)}-${hex.substring(8, 12)}-'
        '${hex.substring(12, 16)}-${hex.substring(16, 20)}-'
        '${hex.substring(20)}';
  }
}
