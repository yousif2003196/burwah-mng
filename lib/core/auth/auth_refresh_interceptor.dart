import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart';

import 'package:barwah_app/core/auth/auth_session.dart';
import 'package:barwah_app/core/auth/auth_token_store.dart';
import 'package:barwah_app/core/network/api_consumer.dart';
import 'package:barwah_app/core/network/api_endpoints.dart';

/// On a 401, refreshes the token once via [ApiEndpoints.refreshToken], retries
/// the request, and persists the new tokens.
/// If the refresh fails, the session is cleared (memory and storage) and
/// [onSessionExpired] is called to return to the login screen.
class AuthRefreshInterceptor extends Interceptor {
  AuthRefreshInterceptor({
    required this.baseUrl,
    required this.client,
    required this.deviceIdProvider,
    required this.tokenStore,
    this.onSessionExpired,
  });

  final String baseUrl;
  final Dio client;

  /// The refresh request uses a separate Dio, so `X-Device-Id` is added here.
  final ApiDeviceIdProvider deviceIdProvider;
  final AuthTokenStore tokenStore;
  final void Function()? onSessionExpired;

  Future<bool>? _refreshing;

  @override
  Future<void> onError(
    DioException err,
    ErrorInterceptorHandler handler,
  ) async {
    final request = err.requestOptions;
    // The account was suspended by the head of supervisors: end the session and
    // show the suspension message.
    final suspended = AuthSession.suspensionFrom(err.response?.data);
    if (suspended != null &&
        AuthSession.isSignedIn &&
        !ApiEndpoints.loginRoutes.contains(request.path)) {
      AuthSession.suspendedMessage = suspended;
      AuthSession.clear();
      await _forgetSavedTokens();
      onSessionExpired?.call();
      return handler.next(err);
    }
    // The session was revoked on purpose (password changed with "sign out of
    // every device"): no refresh can bring it back, so go to login with a
    // clear message.
    final revoked = AuthSession.revokedFrom(err.response?.data);
    if (revoked != null &&
        AuthSession.isSignedIn &&
        !ApiEndpoints.authPaths.contains(request.path)) {
      AuthSession.revokedMessage = revoked;
      AuthSession.clear();
      await _forgetSavedTokens();
      onSessionExpired?.call();
      return handler.next(err);
    }
    final isAuthCall = ApiEndpoints.authPaths.contains(request.path);
    final alreadyRetried = request.extra['retried'] == true;
    if (err.response?.statusCode != 401 ||
        isAuthCall ||
        alreadyRetried ||
        !AuthSession.isSignedIn ||
        (AuthSession.refreshToken ?? '').isEmpty) {
      return handler.next(err);
    }

    final ok = await (_refreshing ??= _refresh().whenComplete(() {
      _refreshing = null;
    }));
    if (!ok) {
      AuthSession.clear();
      await _forgetSavedTokens();
      onSessionExpired?.call();
      return handler.next(err);
    }

    try {
      request.extra['retried'] = true;
      request.headers['Authorization'] = 'Bearer ${AuthSession.accessToken}';
      final response = await client.fetch<dynamic>(request);
      handler.resolve(response);
    } on DioException catch (retryError) {
      handler.next(retryError);
    }
  }

  Future<bool> _refresh() async {
    try {
      final plain = Dio(BaseOptions(
        baseUrl: baseUrl.endsWith('/') ? baseUrl : '$baseUrl/',
        connectTimeout: const Duration(seconds: 15),
        receiveTimeout: const Duration(seconds: 30),
        headers: {ApiConsumer.deviceIdHeader: await deviceIdProvider()},
      ));
      final response = await plain.post<Object>(
        ApiEndpoints.refreshToken,
        data: {
          'token': AuthSession.accessToken,
          'refreshToken': AuthSession.refreshToken,
        },
      );
      final body = response.data;
      if (body is! Map<String, dynamic>) return false;
      final token = '${body['token'] ?? ''}';
      final refresh = '${body['refreshToken'] ?? ''}';
      if (token.isEmpty || refresh.isEmpty) return false;
      AuthSession.updateTokens(token: token, refresh: refresh);
      await _saveTokens(token, refresh);
      return true;
    } on DioException catch (error) {
      final suspended = AuthSession.suspensionFrom(error.response?.data);
      if (suspended != null) AuthSession.suspendedMessage = suspended;
      // A refresh token revoked by a password change.
      if (suspended == null && error.response?.statusCode == 401) {
        AuthSession.revokedMessage ??= AuthSession.revokedFrom(error.response?.data) ??
            'انتهت جلستك، ربما تم تغيير كلمة المرور. سجّل الدخول من جديد.';
      }
      return false;
    } on Object {
      return false;
    }
  }

  /// A failed save does not fail the current request; at worst the user signs
  /// in again after restarting the app.
  Future<void> _saveTokens(String token, String refresh) async {
    try {
      await tokenStore.save(accessToken: token, refreshToken: refresh);
    } on Object catch (error) {
      debugPrint('Saving refreshed tokens failed: $error');
    }
  }

  Future<void> _forgetSavedTokens() async {
    try {
      await tokenStore.clear();
    } on Object catch (error) {
      debugPrint('Clearing saved tokens failed: $error');
    }
  }
}
