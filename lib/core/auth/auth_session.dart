import 'package:barwah_app/core/push/push_service.dart';
import 'package:barwah_app/core/realtime/realtime_hub.dart';

/// جلسة الدخول الحالية (توكن الباك إند) في الذاكرة.
///
/// تُملأ عند تسجيل دخول ناجح أو عند استعادة جلسة محفوظة، وتُمسح عند الخروج،
/// وتقرأها طبقة الشبكة لإضافة `Authorization: Bearer` لكل طلب. الحفظ بين
/// مرات التشغيل مسؤولية `AuthTokenStore` ومستودع المصادقة.
class AuthSession {
  AuthSession._();

  static String? accessToken;
  static String? refreshToken;

  /// بيانات الحساب الحالي (من رد تسجيل الدخول).
  static String name = '';
  static String email = '';
  static String backendRole = '';

  /// رسالة التعليق من السيرفر (code = account_suspended) لما الحساب يتعلّق من
  /// رئيس المشرفين؛ شاشة الدخول بتعرضها مرة واحدة ثم تمسحها.
  static String? suspendedMessage;

  /// يرجّع رسالة التعليق من رد السيرفر لو موجودة.
  static String? suspensionFrom(Object? body) {
    if (body is! Map) return null;
    if ('${body['code'] ?? ''}' != 'account_suspended') return null;
    final message = '${body['message'] ?? ''}'.trim();
    return message.isEmpty ? 'حسابك معلّق من قبل المدير التنفيذي.' : message;
  }

  /// يُستدعى عند انتهاء الجلسة نهائيًا (فشل تجديد التوكن) للعودة لشاشة الدخول.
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
    // إشعارات ومحادثات لحظية.
    RealtimeHub.instance.start();
    // إشعارات الموبايل والتطبيق مقفول.
    PushService.instance.register();
  }

  /// يحدّث التوكنات بعد تجديدها مع الإبقاء على بيانات الحساب.
  static void updateTokens({required String token, required String refresh}) {
    accessToken = token;
    refreshToken = refresh;
    // لو فشل الاتصال اللحظي بالتوكن القديم (جلسة مستعادة منتهية) يُعاد الآن.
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
