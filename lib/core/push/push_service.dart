import 'dart:async';
import 'dart:io' show Platform;

import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/material.dart';

import 'package:barwah_app/core/auth/auth_session.dart';
import 'package:barwah_app/core/di/injection_container.dart';
import 'package:barwah_app/core/localization/app_locale_controller.dart';
import 'package:barwah_app/core/network/api_consumer.dart';
import 'package:barwah_app/features/messaging/presentation/screens/ad_owner_chat_screen.dart';
import 'package:barwah_app/features/messaging/presentation/screens/server_notifications_screen.dart';
import 'package:barwah_app/features/products_unified/data/products_models.dart';
import 'package:barwah_app/features/products_unified/presentation/screens/products_notifications_screen.dart';

/// إشعارات Firebase (FCM): بتوصل للمشرف حتى لو التطبيق مقفول.
///
/// - بعد الدخول: بنسجّل توكن الجهاز في `api/Notification/RegisterDevice`.
/// - عند الخروج: بنشيله من `api/Notification/UnregisterDevice`.
/// - لما المشرف يدوس على الإشعار: الشات بيفتح المحادثة، والباقي بيفتح شاشة الإشعارات
///   وفوقها نفس الشاشة اللي بتفتح لو داس على الإشعار من جوه التطبيق.
///
/// لو `android/app/google-services.json` مش موجود، Firebase مش بيشتغل والتطبيق بيكمل عادي.
class PushService {
  PushService._();
  static final PushService instance = PushService._();

  /// مفتاح الـ Navigator بتاع التطبيق (بيتحط من BarwahApp) عشان نفتح الشاشة عند الضغط.
  GlobalKey<NavigatorState>? navigatorKey;

  bool _ready = false;
  String? _token;
  RemoteMessage? _pending;
  StreamSubscription<String>? _refreshSub;

  ApiConsumer get _api => sl<ApiConsumer>(instanceName: 'berwah');

  /// بتتنادي مرة واحدة في main قبل runApp.
  Future<void> init() async {
    try {
      await Firebase.initializeApp();
      _ready = true;
    } catch (e) {
      debugPrint('Firebase is off (google-services.json missing?): $e');
      return;
    }
    FirebaseMessaging.onMessageOpenedApp.listen(_handleTap);
    try {
      _pending = await FirebaseMessaging.instance.getInitialMessage();
    } catch (_) {}
    _refreshSub = FirebaseMessaging.instance.onTokenRefresh.listen((t) {
      _token = t;
      if (AuthSession.isSignedIn) unawaited(_send(t));
    });
  }

  /// بعد الدخول (أو استعادة الجلسة): نطلب الإذن ونسجّل الجهاز.
  Future<void> register() async {
    if (!_ready || !AuthSession.isSignedIn) return;
    try {
      await FirebaseMessaging.instance.requestPermission();
      final token = await FirebaseMessaging.instance.getToken();
      if (token == null || token.isEmpty) return;
      _token = token;
      await _send(token);
    } catch (e) {
      debugPrint('Push register failed: $e');
    }
    // إشعار اتداس عليه والتطبيق كان مقفول: نفتحه بعد ما الدخول يخلص.
    final pending = _pending;
    _pending = null;
    if (pending != null) {
      WidgetsBinding.instance.addPostFrameCallback((_) => _handleTap(pending));
    }
  }

  /// عند الخروج: [accessToken] هو توكن الجلسة قبل ما يتمسح.
  Future<void> unregister(String? accessToken) async {
    final token = _token;
    if (!_ready || token == null || (accessToken ?? '').trim().isEmpty) return;
    try {
      await _api.post<Object>(
        'api/Notification/UnregisterDevice',
        data: {'token': token},
        headers: {'Authorization': 'Bearer ${accessToken!.trim()}'},
      );
    } catch (_) {}
  }

  Future<void> _send(String token) async {
    try {
      await _api.post<Object>('api/Notification/RegisterDevice', data: {
        'token': token,
        'platform': Platform.isIOS ? 'ios' : 'android',
        'language': AppLocaleController.instance.isArabic ? 'ar' : 'en',
      });
    } catch (e) {
      debugPrint('RegisterDevice failed: $e');
    }
  }

  void _handleTap(RemoteMessage message) {
    if (!AuthSession.isSignedIn) {
      _pending = message;
      return;
    }
    final navigator = navigatorKey?.currentState;
    if (navigator == null) {
      _pending = message;
      return;
    }
    final data = message.data;
    final type = '${data['type'] ?? ''}';
    final refId = int.tryParse('${data['refId'] ?? ''}') ?? 0;
    final title = message.notification?.title ?? '${data['title'] ?? ''}';
    final body = message.notification?.body ?? '${data['body'] ?? ''}';
    final arabic = AppLocaleController.instance.isArabic;

    if (type == 'chat' && refId > 0) {
      navigator.push(MaterialPageRoute<void>(
        builder: (_) => AdOwnerChatScreen(
          adId: 0,
          conversationId: refId,
          title: title.isEmpty ? (arabic ? 'محادثة' : 'Chat') : title,
        ),
      ));
      return;
    }
    if (isProductsSupervisor) {
      navigator.push(MaterialPageRoute<void>(builder: (_) => const ProductsNotificationsScreen()));
      final notice = ProductsNotice(title: title, message: body, type: type, refId: refId > 0 ? refId : null);
      final target = productsNoticeTarget(navigator.context, notice);
      if (target != null) navigator.push(MaterialPageRoute<void>(builder: (_) => target));
      return;
    }
    navigator.push(MaterialPageRoute<void>(
      builder: (_) => ServerNotificationsScreen(
        title: arabic ? 'الإشعارات' : 'Notifications',
        openNotice: (title: title, message: body, type: type, refId: refId > 0 ? refId : null),
      ),
    ));
  }

  Future<void> dispose() async => _refreshSub?.cancel();
}
