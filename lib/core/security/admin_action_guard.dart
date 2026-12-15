import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:local_auth/local_auth.dart';

import 'package:barwah_app/core/auth/auth_session.dart';
import 'package:barwah_app/core/push/push_service.dart';
import 'package:barwah_app/features/admin/presentation/widgets/admin_pin_dialog.dart';

/// Before any decision the general admin takes, the phone asks for the
/// fingerprint / Face ID / the device's own PIN-pattern-password
/// (`biometricOnly: false`). If the device has no screen lock at all, the
/// server PIN is asked instead (checked on the server, never locally).
///
/// Other roles pass without a prompt. One confirmation covers the requests
/// of the same decision for [grace] (one tap can send two requests).
Future<bool> confirmAdminAction(BuildContext context, {String? reason}) =>
    AdminActionGuard.confirm(context: context, reason: reason);

abstract final class AdminActionGuard {
  static final LocalAuthentication _auth = LocalAuthentication();
  static const grace = Duration(seconds: 20);
  static DateTime? _passedAt;
  static Future<bool>? _inFlight;

  static bool get appliesToCurrentUser =>
      AuthSession.isSignedIn && AuthSession.backendRole == 'Admin';

  static const defaultReason = 'أكّد هويتك عشان تنفّذ القرار ده';

  static Future<bool> confirm({BuildContext? context, String? reason}) {
    if (!appliesToCurrentUser) return Future.value(true);
    final passed = _passedAt;
    if (passed != null && DateTime.now().difference(passed) < grace) {
      return Future.value(true);
    }
    // Read the context only after the device prompt, and only if still mounted.
    BuildContext? contextNow() => context != null && context.mounted ? context : null;
    return _inFlight ??= _authenticate(contextNow, reason ?? defaultReason).then((ok) {
      if (ok) _passedAt = DateTime.now();
      return ok;
    }).whenComplete(() => _inFlight = null);
  }

  /// Forget the last confirmation (e.g. on sign-out).
  static void reset() => _passedAt = null;

  static Future<bool> _authenticate(BuildContext? Function() context, String reason) async {
    var supported = false;
    try {
      supported = !kIsWeb && await _auth.isDeviceSupported();
    } on PlatformException {
      supported = false;
    } on MissingPluginException {
      supported = false;
    }
    if (!supported) return _serverPinFallback(context, reason);

    try {
      return await _auth.authenticate(
        localizedReason: reason,
        biometricOnly: false,
        persistAcrossBackgrounding: true,
      );
    } on LocalAuthException catch (error) {
      switch (error.code) {
        // No screen lock on the device at all, or no prompt can be shown:
        // the server PIN instead.
        case LocalAuthExceptionCode.noCredentialsSet:
        case LocalAuthExceptionCode.noBiometricHardware:
        case LocalAuthExceptionCode.uiUnavailable:
        case LocalAuthExceptionCode.userRequestedFallback:
          return _serverPinFallback(context, reason);
        default:
          debugPrint('Admin device authentication failed: ${error.code.name}');
          return false;
      }
    } on PlatformException catch (error) {
      debugPrint('Admin device authentication unavailable: ${error.code}');
      return _serverPinFallback(context, reason);
    } on MissingPluginException {
      return _serverPinFallback(context, reason);
    }
  }

  static Future<bool> _serverPinFallback(BuildContext? Function() context, String reason) async {
    final target = context() ??
        PushService.instance.navigatorKey?.currentState?.overlay?.context;
    if (target == null || !target.mounted) return false;
    return confirmAdminPin(
      target,
      force: true,
      reasonAr: '$reason\n(الجهاز ده من غير قفل شاشة، فهنتأكد برمز PIN من السيرفر.)',
      reasonEn: 'Confirm your identity to take this decision.\n'
          '(This device has no screen lock, so your server PIN is used.)',
    );
  }
}

/// Every mutating request (POST / PUT / PATCH / DELETE) the general admin
/// sends is a decision: it waits for [AdminActionGuard.confirm] first. Sign-in,
/// notifications, chat messages and the PIN check itself are not decisions
/// and pass untouched. A refused confirmation fails the request with a
/// readable 400 message, so every screen shows it like a server error.
class AdminActionInterceptor extends Interceptor {
  static const _mutating = {'POST', 'PUT', 'PATCH', 'DELETE'};
  static const _passedKey = 'adminActionConfirmed';

  static final RegExp _exempt = RegExp(
    r'^/?api/(Account|Notification|Chat|ReviewTimer)/'
    // The admin's own account screens confirm on the device themselves
    // before the dialog opens (and pin/verify is the fallback itself).
    r'|^/?api/AdminAccount/'
    r'|/messages?$'
    r'|/ping$'
    r'|/coupons/check$',
    caseSensitive: false,
  );

  static const cancelledMessage =
      'اتلغى الإجراء: لازم تأكّد هويتك (بصمة / Face ID / قفل الجهاز) قبل أي قرار.';

  @override
  Future<void> onRequest(RequestOptions options, RequestInterceptorHandler handler) async {
    if (!_needsConfirmation(options)) return handler.next(options);
    bool ok;
    try {
      ok = await AdminActionGuard.confirm();
    } on Object catch (error) {
      debugPrint('Admin action confirmation failed: $error');
      ok = false;
    }
    if (ok) {
      options.extra[_passedKey] = true;
      return handler.next(options);
    }
    handler.reject(
      DioException(
        requestOptions: options,
        type: DioExceptionType.badResponse,
        response: Response<Object?>(
          requestOptions: options,
          statusCode: 400,
          data: const {
            'status': 'error',
            'code': 'admin_auth_cancelled',
            'message': cancelledMessage,
          },
        ),
        message: cancelledMessage,
      ),
    );
  }

  static bool _needsConfirmation(RequestOptions options) {
    if (!_mutating.contains(options.method.toUpperCase())) return false;
    if (!AdminActionGuard.appliesToCurrentUser) return false;
    if (options.extra[_passedKey] == true || options.extra['retried'] == true) return false;
    final path = options.uri.path;
    return !_exempt.hasMatch(path) && !_exempt.hasMatch(options.path);
  }
}
