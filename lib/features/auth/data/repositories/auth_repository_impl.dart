import 'package:dartz/dartz.dart';
import 'package:flutter/foundation.dart';

import 'package:barwah_app/core/auth/auth_session.dart';
import 'package:barwah_app/core/auth/auth_token_store.dart';
import 'package:barwah_app/core/auth/jwt_claims.dart';
import 'package:barwah_app/core/errors/failures.dart';
import 'package:barwah_app/features/admin/data/datasources/admin_managed_account_store.dart';
import 'package:barwah_app/features/admin/data/datasources/admin_security_store.dart';
import 'package:barwah_app/features/admin/data/datasources/head_account_store.dart';
import 'package:barwah_app/features/admin/data/services/head_access_policy.dart';
import 'package:barwah_app/features/auth/data/datasources/auth_api_data_source.dart';
import 'package:barwah_app/features/auth/data/datasources/session_user_store.dart';
import 'package:barwah_app/features/auth/data/models/session_user_model.dart';
import 'package:barwah_app/features/auth/domain/entities/user_entity.dart';
import 'package:barwah_app/features/auth/domain/entities/user_role.dart';
import 'package:barwah_app/features/auth/domain/repositories/auth_repository.dart';
import 'package:barwah_app/features/head_supervisor/data/datasources/head_supervisor_roster_store.dart';

/// Server-only sign-in; there are no local or demo accounts.
/// The session persists across launches: tokens in [AuthTokenStore] (secure
/// storage) and the non-sensitive account data in [SessionUserStore].
class AuthRepositoryImpl implements AuthRepository {
  final AdminSecurityStore adminSecurity;
  final HeadAccountStore headAccounts;
  final HeadSupervisorRosterStore supervisorRoster;
  final AdminManagedAccountStore managedAccounts;
  final AuthApiDataSource api;
  final AuthTokenStore tokenStore;
  final SessionUserStore userStore;

  AuthRepositoryImpl({
    required this.adminSecurity,
    required this.headAccounts,
    required this.supervisorRoster,
    required this.api,
    AdminManagedAccountStore? managedAccounts,
    AuthTokenStore? tokenStore,
    SessionUserStore? userStore,
  })  : managedAccounts = managedAccounts ?? AdminManagedAccountStore(),
        tokenStore = tokenStore ?? AuthTokenStore(),
        userStore = userStore ?? SessionUserStore();

  /// The local session is cleared first so the user is signed out immediately
  /// even if the server doesn't respond; then this device's server session is
  /// revoked with the token that was in use.
  @override
  Future<void> logout() async {
    final accessToken = AuthSession.accessToken?.trim() ?? '';
    AuthSession.clear();
    HeadAccessPolicy.activeEmail = null;
    await _forgetSavedSession();
    if (accessToken.isNotEmpty) await _revokeServerSession(accessToken);
  }

  /// A failed server revoke doesn't restore the local session; the token
  /// expires on its own.
  Future<void> _revokeServerSession(String accessToken) async {
    try {
      await AuthSession.pushUnregistered.timeout(const Duration(seconds: 15), onTimeout: () {});
      await api.logout(accessToken: accessToken);
    } on Object catch (error) {
      debugPrint('Revoking the server session failed: $error');
    }
  }

  @override
  Future<Either<Failure, UserEntity>> login({
    required String email,
    required String password,
  }) async {
    HeadAccessPolicy.activeEmail = null;

    final normalizedEmail = email.trim().toLowerCase();
    final emailParts = normalizedEmail.split('@');
    if (emailParts.length != 2 ||
        emailParts.first.isEmpty ||
        emailParts.last.isEmpty ||
        password.trim().isEmpty) {
      return const Left(AuthFailure('يرجى إدخال البريد الإلكتروني وكلمة المرور'));
    }

    try {
      final result = await api.login(normalizedEmail, password);
      if (result == null) {
        return const Left(AuthFailure(
            'تعذر الاتصال بالسيرفر. تحقق من الإنترنت وحاول مرة أخرى.'));
      }
      final user = SessionUserModel(
        userId: result.userId,
        email: result.email,
        name: result.name,
        role: result.backendRole,
        lastLogin: result.lastLogin,
      );
      final entity = _startSession(
        accessToken: result.token,
        refreshToken: result.refreshToken,
        user: user,
        role: result.role,
      );
      if (result.role == UserRole.headOfSupervisors) {
        HeadAccessPolicy.activeEmail = normalizedEmail;
      }
      await _saveSession(
        accessToken: result.token,
        refreshToken: result.refreshToken,
        user: user,
      );
      return Right(entity);
    } on ApiLoginRejected catch (rejected) {
      return Left(AuthFailure(rejected.message));
    }
  }

  @override
  Future<Either<Failure, UserEntity?>> restoreSession() async {
    try {
      final tokens = await tokenStore.read();
      final user = await userStore.load();
      if (tokens == null && user == null) return const Right(null);
      final backendRole = tokens == null || user == null
          ? null
          : AuthApiDataSource.resolveBackendRole(
              reportedRole: user.role,
              token: tokens.accessToken,
            );
      final role =
          backendRole == null ? null : AuthApiDataSource.roleFor(backendRole);
      if (tokens == null ||
          user == null ||
          backendRole == null ||
          role == null ||
          _cannotRenew(tokens.accessToken, tokens.refreshToken)) {
        // Incomplete session (e.g. tokens left in the Keychain after a
        // reinstall), a role that is no longer allowed, or an expired token
        // with no refresh token: clear what's left and start from the login
        // screen.
        await _forgetSavedSession();
        return const Right(null);
      }
      final entity = _startSession(
        accessToken: tokens.accessToken,
        refreshToken: tokens.refreshToken,
        user: SessionUserModel(
          userId: user.userId,
          email: user.email,
          name: user.name,
          role: backendRole,
          lastLogin: user.lastLogin,
        ),
        role: role,
      );
      if (role == UserRole.headOfSupervisors) {
        HeadAccessPolicy.activeEmail = user.email.toLowerCase();
      }
      return Right(entity);
    } on Object catch (error) {
      debugPrint('Restoring the saved session failed: $error');
      await _forgetSavedSession();
      return const Left(AuthFailure('تعذرت استعادة الجلسة المحفوظة.'));
    }
  }

  /// An expired token is refreshed on the first 401 by
  /// `AuthRefreshInterceptor`; without a refresh token there's no point
  /// restoring it.
  bool _cannotRenew(String accessToken, String refreshToken) {
    if (refreshToken.trim().isNotEmpty) return false;
    final claims = JwtClaims.tryParse(accessToken);
    return claims != null && claims.isExpiredAt(DateTime.now());
  }

  UserEntity _startSession({
    required String accessToken,
    required String refreshToken,
    required SessionUserModel user,
    required UserRole role,
  }) {
    AuthSession.start(
      token: accessToken,
      refresh: refreshToken,
      name: user.name,
      email: user.email,
      backendRole: user.role,
    );
    return UserEntity(
      id: user.userId,
      name: user.name.isEmpty ? user.email : user.name,
      email: user.email,
      role: role,
      roleBadgeCode: user.role,
    );
  }

  /// A failed save doesn't fail the sign-in: the session stays valid until the
  /// app closes, and the user signs in again after that.
  Future<void> _saveSession({
    required String accessToken,
    required String refreshToken,
    required SessionUserModel user,
  }) async {
    try {
      await tokenStore.save(
        accessToken: accessToken,
        refreshToken: refreshToken,
      );
      await userStore.save(user);
    } on Object catch (error) {
      debugPrint('Saving the session failed: $error');
      await _forgetSavedSession();
    }
  }

  /// Clearing either part of the saved session is enough to prevent restoring
  /// it, so both are attempted independently.
  Future<void> _forgetSavedSession() async {
    try {
      await userStore.clear();
    } on Object catch (error) {
      debugPrint('Clearing the saved session user failed: $error');
    }
    try {
      await tokenStore.clear();
    } on Object catch (error) {
      debugPrint('Clearing the saved tokens failed: $error');
    }
  }
}
