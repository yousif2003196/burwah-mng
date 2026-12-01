import 'package:flutter_secure_storage/flutter_secure_storage.dart';

/// Session tokens kept in the platform secure storage (Keychain on iOS,
/// Keystore on Android) so the session survives app restarts.
class AuthTokenStore {
  static const _storage = FlutterSecureStorage();
  static const _accessTokenKey = 'auth_access_token';
  static const _refreshTokenKey = 'auth_refresh_token';

  Future<void> save({
    required String accessToken,
    required String refreshToken,
  }) async {
    await _storage.write(key: _accessTokenKey, value: accessToken);
    await _storage.write(key: _refreshTokenKey, value: refreshToken);
  }

  Future<({String accessToken, String refreshToken})?> read() async {
    final accessToken = await _storage.read(key: _accessTokenKey);
    if (accessToken == null || accessToken.isEmpty) return null;
    final refreshToken = await _storage.read(key: _refreshTokenKey);
    return (accessToken: accessToken, refreshToken: refreshToken ?? '');
  }

  Future<void> clear() async {
    await _storage.delete(key: _accessTokenKey);
    await _storage.delete(key: _refreshTokenKey);
  }
}
