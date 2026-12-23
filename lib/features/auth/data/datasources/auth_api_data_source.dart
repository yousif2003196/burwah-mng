import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart';

import 'package:barwah_app/core/auth/auth_session.dart';
import 'package:barwah_app/core/auth/jwt_claims.dart';
import 'package:barwah_app/core/network/api_consumer.dart';
import 'package:barwah_app/core/network/api_endpoints.dart';
import 'package:barwah_app/features/auth/data/models/session_user_model.dart';
import 'package:barwah_app/features/auth/domain/entities/user_role.dart';

class ApiLoginResult {
  const ApiLoginResult({
    required this.userId,
    required this.name,
    required this.email,
    required this.role,
    required this.backendRole,
    required this.token,
    required this.refreshToken,
    this.lastLogin,
  });

  final String userId;
  final String name;
  final String email;
  final UserRole role;

  /// The resolved role (from `data.role`, or from the token).
  final String backendRole;
  final String token;
  final String refreshToken;
  final DateTime? lastLogin;
}

/// Why sign-in failed: wrong credentials (401) or a role not allowed in this
/// app.
class ApiLoginRejected implements Exception {
  const ApiLoginRejected(this.message, {this.credentialsWrong = false});
  final String message;
  final bool credentialsWrong;

  static const wrongCredentials = ApiLoginRejected(
    'البريد الإلكتروني أو كلمة المرور غير صحيحة',
    credentialsWrong: true,
  );

  static const notAllowed = ApiLoginRejected(
    'هذا الحساب غير مصرّح له بدخول تطبيق الإدارة.',
  );
}

enum _AttemptOutcome { success, wrongCredentials, notAllowed, unreachable }

/// Authentication against the backend (auth.md section 3.1 and table 8).
/// Sign-in tries [ApiEndpoints.loginRoutes] in order: `LoginForSupervisor` for
/// all supervisors and their head, then `Account/Login` for Admin and
/// Accountant accounts, which the doc doesn't cover. The server's 401 message
/// isn't shown as is because it reveals whether the email is registered.
class AuthApiDataSource {
  AuthApiDataSource({required this.apiConsumer});

  final ApiConsumer apiConsumer;

  /// Backend roles allowed into the management app.
  static UserRole? roleFor(String backendRole) => switch (backendRole) {
        'Admin' => UserRole.admin,
        'BossOfSupervisor' => UserRole.headOfSupervisors,
        'SupervisorForAd' => UserRole.productSupervisor,
        // مشرف المنتجات الجديدة والمستعمل بقوا حساب واحد.
        'SupervisorUsed' => UserRole.productSupervisor,
        'SupervisorForWasalny' => UserRole.wasalnyRidesSupervisor,
        'SupervisorForMerchant' => UserRole.merchantSupervisor,
        'SupervisorForServices' || 'SupervisorForSR' =>
          UserRole.servicesSupervisor,
        'SupervisorForDelivery' => UserRole.couriersSupervisor,
        'SupervisorOfGovernorate' => UserRole.trafficManager,
        'Accountant' => UserRole.financialSupervisor,
        _ => null,
      };

  /// Returns the first allowed role: the role in `data.role`, then the token's
  /// roles (`LoginForSupervisor` may return a generic role such as
  /// `Supervisor`).
  static String? resolveBackendRole({
    required String reportedRole,
    required String token,
  }) {
    if (roleFor(reportedRole) != null) return reportedRole;
    final tokenRoles = JwtClaims.tryParse(token)?.roles ?? const <String>[];
    for (final role in tokenRoles) {
      if (roleFor(role) != null) return role;
    }
    return null;
  }

  /// Returns `null` when the server can't be reached, and throws
  /// [ApiLoginRejected] when the account is rejected.
  Future<ApiLoginResult?> login(String email, String password) async {
    final outcomes = <_AttemptOutcome>{};
    for (final route in ApiEndpoints.loginRoutes) {
      final (outcome, result) = await _attempt(route, email, password);
      if (outcome == _AttemptOutcome.success && result != null) return result;
      outcomes.add(outcome);
    }
    // "Account exists but its role isn't allowed" wins over "wrong credentials"
    // from the other route.
    if (outcomes.contains(_AttemptOutcome.notAllowed)) {
      throw ApiLoginRejected.notAllowed;
    }
    if (outcomes.contains(_AttemptOutcome.wrongCredentials)) {
      throw ApiLoginRejected.wrongCredentials;
    }
    return null;
  }

  /// Revokes this device's session on the server. The token is passed
  /// explicitly because the local session may be cleared before the request is
  /// sent.
  Future<void> logout({required String accessToken}) async {
    await apiConsumer.post<Object>(
      ApiEndpoints.logout,
      // The server rejects a POST with no content length (411).
      data: const <String, Object?>{},
      headers: {'Authorization': 'Bearer $accessToken'},
    );
  }

  Future<(_AttemptOutcome, ApiLoginResult?)> _attempt(
    String route,
    String email,
    String password,
  ) async {
    try {
      final response = await apiConsumer.post<Object>(
        route,
        data: {'email': email, 'password': password},
      );
      return _parse(response.data, email);
    } on DioException catch (error) {
      // A suspended supervisor: no point trying another route; the message is
      // shown as is.
      final suspended = AuthSession.suspensionFrom(error.response?.data);
      if (suspended != null) {
        AuthSession.suspendedMessage = suspended;
        throw ApiLoginRejected(suspended);
      }
      // Too many wrong attempts: the account is locked for a while. The next
      // route is not tried, and the server's message says how long is left.
      if (error.response?.statusCode == 429) {
        final body = error.response?.data;
        final message = body is Map ? '${body['message'] ?? ''}'.trim() : '';
        throw ApiLoginRejected(
          message.isEmpty ? 'محاولات كتير. استنى شوية وجرّب تاني.' : message,
        );
      }
      return (_outcomeForError(error, route), null);
    }
  }

  (_AttemptOutcome, ApiLoginResult?) _parse(Object? body, String email) {
    if (body is! Map<String, dynamic>) {
      return (_AttemptOutcome.unreachable, null);
    }
    final status = '${body['status'] ?? ''}'.toLowerCase();
    final token = '${body['token'] ?? ''}'.trim();
    final data = body['data'];
    if (status == 'error' || status == 'fail') {
      return (_AttemptOutcome.wrongCredentials, null);
    }
    if (data is! Map<String, dynamic> || token.isEmpty) {
      return (_AttemptOutcome.unreachable, null);
    }

    final user = SessionUserModel.fromJson(data);
    final backendRole =
        resolveBackendRole(reportedRole: user.role, token: token);
    final role = backendRole == null ? null : roleFor(backendRole);
    if (backendRole == null || role == null) {
      return (_AttemptOutcome.notAllowed, null);
    }
    return (
      _AttemptOutcome.success,
      ApiLoginResult(
        userId: user.userId,
        name: user.name,
        email: user.email.isEmpty ? email : user.email,
        role: role,
        backendRole: backendRole,
        token: token,
        refreshToken: '${body['refreshToken'] ?? ''}'.trim(),
        lastLogin: user.lastLogin,
      ),
    );
  }

  _AttemptOutcome _outcomeForError(DioException error, String route) {
    final code = error.response?.statusCode;
    switch (code) {
      case 400 || 401 || 404:
        // 404: the account doesn't exist on this route, so the next route is
        // tried.
        return _AttemptOutcome.wrongCredentials;
      case 403:
        return _AttemptOutcome.notAllowed;
      default:
        debugPrint('Login on $route failed (${code ?? error.type}).');
        return _AttemptOutcome.unreachable;
    }
  }
}
