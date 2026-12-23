import 'package:barwah_app/core/auth/supervisor_scope.dart';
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

  /// Who suspended the account and for how long, from the last suspension
  /// response: by (`trafficManager` | `headOfSupervisors`), byName, until,
  /// reason. The suspension dialog reads it.
  static Map<String, Object?>? suspensionDetails;

  /// Set when the server ended this session on purpose (`session_revoked`,
  /// e.g. the traffic manager changed the password and signed the supervisor
  /// out); the login screen shows it instead of "session expired".
  static String? revokedMessage;

  static String? revokedFrom(Object? body) {
    if (body is! Map) return null;
    if ('${body['code'] ?? ''}' != 'session_revoked') return null;
    final message = '${body['message'] ?? ''}'.trim();
    return message.isEmpty
        ? 'تم إنهاء جلستك، غالبًا بسبب تغيير كلمة المرور. سجّل الدخول من جديد.'
        : message;
  }

  static String? suspensionFrom(Object? body) {
    if (body is! Map) return null;
    if ('${body['code'] ?? ''}' != 'account_suspended') return null;
    suspensionDetails = {
      'by': body['suspendedBy'],
      'byName': body['suspendedByName'],
      'until': body['suspendedUntil'],
      'reason': body['reason'],
    };
    final message = '${body['message'] ?? ''}'.trim();
    return message.isEmpty ? 'حسابك معلّق.' : message;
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

  /// The general admin's PIN has just passed: the server refuses the live connection
  /// and the push registration of an admin session until then, so both start here.
  static void secondFactorPassed() {
    if (!isSignedIn) return;
    RealtimeHub.instance.start();
    PushService.instance.register();
  }

  /// Done when the last sign-out has taken this phone off the account's push
  /// notifications; the session must not be ended on the server before that.
  static Future<void> pushUnregistered = Future<void>.value();

  static void clear() {
    // نشيل الجهاز من إشعارات الحساب ده قبل ما التوكن يتمسح.
    pushUnregistered = PushService.instance.unregister(accessToken);
    accessToken = null;
    refreshToken = null;
    name = '';
    email = '';
    backendRole = '';
    SupervisorScope.clear();
    RealtimeHub.instance.stop();
  }

  static Future<String?> tokenProvider() async => accessToken;
}
