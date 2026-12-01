import 'package:barwah_app/core/push/push_service.dart';
import 'package:barwah_app/core/realtime/realtime_hub.dart';

/// The current sign-in session (backend tokens) kept in memory.
/// Filled on a successful sign-in or session restore, cleared on logout, and
/// read by the network layer to add `Authorization: Bearer`. Persistence across
/// launches belongs to `AuthTokenStore` and the auth repository.
class AuthSession {
  AuthSession._();

  static String? accessToken;
  static String? refreshToken;

  static String name = '';
  static String email = '';
  static String backendRole = '';

  /// Suspension message from the server (code = account_suspended); the login
  /// screen shows it once, then clears it.
  static String? suspendedMessage;

  static String? suspensionFrom(Object? body) {
    if (body is! Map) return null;
    if ('${body['code'] ?? ''}' != 'account_suspended') return null;
    final message = '${body['message'] ?? ''}'.trim();
    return message.isEmpty ? 'حسابك معلّق من قبل المدير التنفيذي.' : message;
  }

  /// Called when the session ends for good (token refresh failed) to return to
  /// the login screen.
  static void Function()? onExpired;

  static void notifyExpired() => onExpired?.call();

  static bool get isSignedIn => (accessToken ?? '').trim().isNotEmpty;

  static void start({
    required String token,
    String? refresh,
    String name = '',
    String email = '',
    String backendRole = '',
  }) {
    AuthSession.name = name;
    AuthSession.email = email;
    AuthSession.backendRole = backendRole;
    accessToken = token;
    refreshToken = refresh;
    RealtimeHub.instance.start();
    // إشعارات الموبايل والتطبيق مقفول.
    PushService.instance.register();
  }

  static void updateTokens({required String token, required String refresh}) {
    accessToken = token;
    refreshToken = refresh;
    // Restart realtime in case it failed with the old token (expired restored
    // session).
    RealtimeHub.instance.start();
  }

  static void clear() {
    // نشيل الجهاز من إشعارات الحساب ده قبل ما التوكن يتمسح.
    PushService.instance.unregister(accessToken);
    accessToken = null;
    refreshToken = null;
    name = '';
    email = '';
    backendRole = '';
    RealtimeHub.instance.stop();
  }

  static Future<String?> tokenProvider() async => accessToken;
}
