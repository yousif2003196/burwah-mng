import 'package:dio/dio.dart';

import 'package:barwah_app/core/auth/auth_session.dart';
import 'package:barwah_app/core/errors/failure_mapper.dart';
import 'package:barwah_app/core/network/api_consumer.dart';

/// The general admin's own account on the server (`api/AdminAccount`):
/// email, password and the second-factor PIN. The PIN is checked on the
/// server only; there is no offline fallback.
class AdminAccountApi {
  AdminAccountApi(this._api);

  final ApiConsumer _api;

  static const _base = 'api/AdminAccount';
  static const pinVerifyPath = '$_base/pin/verify';
  static const pinStatusPath = '$_base/pin/status';

  Future<AdminPinStatus> pinStatus() => _run(() async {
        final response = await _api.get<Object?>(pinStatusPath);
        return AdminPinStatus.fromJson(_data(response.data));
      });

  Future<String> changeEmail({required String newEmail, required String currentPassword}) =>
      _message('$_base/change-email', {'newEmail': newEmail, 'currentPassword': currentPassword});

  Future<String> changePassword({required String currentPassword, required String newPassword}) =>
      _message('$_base/change-password', {'currentPassword': currentPassword, 'newPassword': newPassword});

  Future<String> setPin({required String pin, required String currentPassword}) async {
    final message = await _message('$_base/pin/set', {'pin': pin, 'currentPassword': currentPassword});
    AuthSession.secondFactorPassed();
    return message;
  }

  Future<String> changePin({required String newPin, String? oldPin, String? currentPassword}) =>
      _message('$_base/pin/change', {
        'newPin': newPin,
        if (oldPin != null && oldPin.isNotEmpty) 'oldPin': oldPin,
        if (currentPassword != null && currentPassword.isNotEmpty) 'currentPassword': currentPassword,
      });

  Future<String> setTwoFactor({required bool enabled, required String pin}) =>
      _message('$_base/pin/two-factor', {'enabled': enabled, 'pin': pin});

  /// Checks the PIN on the server. A wrong PIN is a normal result (with the
  /// attempts left); only network / server failures throw.
  Future<AdminPinCheck> verifyPin(String pin) async {
    try {
      await _api.post<Object?>(pinVerifyPath, data: {'pin': pin});
      AuthSession.secondFactorPassed();
      return const AdminPinCheck.ok();
    } on DioException catch (error) {
      final body = error.response?.data;
      final status = error.response?.statusCode;
      if (body is Map && (status == 400 || status == 423)) {
        final message = serverMessageOf(body) ?? 'الرمز غلط';
        if (body['code'] == 'pin_not_set') return AdminPinCheck.notSet(message);
        if (status == 423 || body['locked'] == true) return AdminPinCheck.locked(message);
        final left = body['remainingAttempts'];
        return AdminPinCheck.wrong(message, left is num ? left.toInt() : null);
      }
      throw AdminAccountException(_errorText(error));
    }
  }

  Future<String> _message(String path, Map<String, Object?> body) => _run(() async {
        final response = await _api.post<Object?>(path, data: body);
        final data = response.data;
        return data is Map ? '${data['message'] ?? ''}'.trim() : '';
      });

  static Map<String, dynamic> _data(Object? body) {
    final data = body is Map ? body['data'] : null;
    return data is Map ? data.map((k, v) => MapEntry('$k', v)) : const {};
  }

  static Future<T> _run<T>(Future<T> Function() call) async {
    try {
      return await call();
    } on DioException catch (error) {
      throw AdminAccountException(_errorText(error));
    }
  }

  static String _errorText(DioException error) {
    final message = serverMessageOf(error.response?.data);
    if (message != null) return message;
    return switch (error.type) {
      DioExceptionType.connectionTimeout ||
      DioExceptionType.sendTimeout ||
      DioExceptionType.receiveTimeout ||
      DioExceptionType.connectionError =>
        'مفيش اتصال بالسيرفر. التحقق لازم يتم على السيرفر، جرّب تاني لما النت يرجع.',
      _ => 'حصلت مشكلة في السيرفر، جرّب تاني.',
    };
  }
}

class AdminAccountException implements Exception {
  const AdminAccountException(this.message);
  final String message;

  @override
  String toString() => message;
}

class AdminPinStatus {
  const AdminPinStatus({
    required this.hasPin,
    required this.twoFactorEnabled,
    required this.locked,
    required this.lockedSeconds,
    required this.remainingAttempts,
  });

  factory AdminPinStatus.fromJson(Map<String, dynamic> json) => AdminPinStatus(
        hasPin: json['hasPin'] == true,
        twoFactorEnabled: json['twoFactorEnabled'] != false,
        locked: json['locked'] == true,
        lockedSeconds: (json['lockedSeconds'] as num?)?.toInt() ?? 0,
        remainingAttempts: (json['remainingAttempts'] as num?)?.toInt() ?? 5,
      );

  final bool hasPin;
  final bool twoFactorEnabled;
  final bool locked;
  final int lockedSeconds;
  final int remainingAttempts;
}

enum AdminPinCheckResult { ok, wrong, locked, notSet }

class AdminPinCheck {
  const AdminPinCheck.ok()
      : result = AdminPinCheckResult.ok,
        message = '',
        remainingAttempts = null;
  const AdminPinCheck.wrong(this.message, this.remainingAttempts) : result = AdminPinCheckResult.wrong;
  const AdminPinCheck.locked(this.message)
      : result = AdminPinCheckResult.locked,
        remainingAttempts = 0;
  const AdminPinCheck.notSet(this.message)
      : result = AdminPinCheckResult.notSet,
        remainingAttempts = null;

  final AdminPinCheckResult result;
  final String message;
  final int? remainingAttempts;

  bool get ok => result == AdminPinCheckResult.ok;
}
