import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:signalr_netcore/signalr_client.dart';

import 'package:barwah_app/core/auth/auth_session.dart';
import 'package:barwah_app/core/di/injection_container.dart';
import 'package:barwah_app/core/network/api_consumer.dart';

class RealtimeNotification {
  const RealtimeNotification({
    required this.title,
    required this.message,
    required this.type,
    required this.refId,
    required this.createdAt,
  });

  final String title;
  final String message;
  final String type;
  final int refId;
  final DateTime createdAt;
}

class RealtimeChatMessage {
  const RealtimeChatMessage({
    required this.id,
    required this.conversationId,
    required this.senderId,
    required this.text,
    required this.createdAt,
  });

  final int id;
  final int conversationId;
  final int senderId;
  final String text;
  final DateTime createdAt;
}

/// One SignalR connection to the backend (`/notificationHub`) while a
/// supervisor is signed in.
class RealtimeHub {
  RealtimeHub._();
  static final RealtimeHub instance = RealtimeHub._();

  String baseUrl = 'https://berwah.runasp.net/';

  HubConnection? _connection;
  bool _starting = false;

  final _notifications = StreamController<RealtimeNotification>.broadcast();
  final _chats = StreamController<RealtimeChatMessage>.broadcast();

  /// عدد الإشعارات الجديدة من آخر مرة المشرف فتح شاشة الإشعارات.
  /// بيتحسب من سجل السيرفر عند الاتصال (عشان يفضل صح بعد قفل التطبيق)،
  /// وبيزيد لايف مع كل إشعار جديد.
  final ValueNotifier<int> unread = ValueNotifier<int>(0);

  String get _seenKey =>
      'notifications_last_seen_v1_${AuthSession.email}_${AuthSession.backendRole}';

  /// تواريخ السيرفر UTC من غير "Z".
  static DateTime? parseServerDate(Object? raw) {
    final text = '${raw ?? ''}'.trim();
    if (text.isEmpty || text == 'null') return null;
    final hasZone =
        text.endsWith('Z') || RegExp(r'[+-]\d\d:?\d\d$').hasMatch(text);
    return DateTime.tryParse(hasZone ? text : '${text}Z')?.toLocal();
  }

  /// آخر وقت المشرف شاف فيه الإشعارات (null لو أول مرة).
  Future<DateTime?> lastSeen() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final ms = prefs.getInt(_seenKey);
      return ms == null ? null : DateTime.fromMillisecondsSinceEpoch(ms);
    } catch (_) {
      return null;
    }
  }

  /// يتنادى لما شاشة الإشعارات تتفتح: يصفّر العداد ويحفظ وقت المشاهدة.
  Future<void> markAllSeen() async {
    unread.value = 0;
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setInt(_seenKey, DateTime.now().millisecondsSinceEpoch);
    } catch (_) {}
  }

  /// يحسب غير المقروء من سجل السيرفر: الإشعارات الأحدث من آخر مشاهدة.
  Future<void> syncUnread() async {
    if (!AuthSession.isSignedIn) return;
    try {
      final seen = await lastSeen();
      if (seen == null) {
        // أول تشغيل على الجهاز: منعتبرش السجل القديم كله جديد.
        await markAllSeen();
        return;
      }
      final response = await sl<ApiConsumer>(instanceName: 'berwah').get<Object>(
        'api/Notification/HistoryOfNotification',
        queryParameters: {'limit': 50},
      );
      final body = response.data;
      final data = body is Map ? body['data'] : body;
      if (data is! List) return;
      var count = 0;
      for (final j in data) {
        if (j is! Map) continue;
        final at = parseServerDate(j['createdAt']);
        if (at != null && at.isAfter(seen)) count++;
      }
      if (AuthSession.isSignedIn) unread.value = count;
    } catch (e) {
      debugPrint('RealtimeHub syncUnread failed: $e');
    }
  }

  Stream<RealtimeNotification> get notifications => _notifications.stream;
  Stream<RealtimeChatMessage> get chats => _chats.stream;

  static Map<String, dynamic>? _first(List<Object?>? args) {
    if (args == null || args.isEmpty) return null;
    final v = args.first;
    return v is Map ? Map<String, dynamic>.from(v) : null;
  }

  static int _int(Object? v) => v is num ? v.toInt() : int.tryParse('$v') ?? 0;

  Future<void> start() async {
    if (!AuthSession.isSignedIn || _starting) return;
    if (_connection?.state == HubConnectionState.Connected) return;
    _starting = true;
    try {
      await stop();
      final root = baseUrl.endsWith('/') ? baseUrl : '$baseUrl/';
      final connection = HubConnectionBuilder()
          .withUrl(
            '${root}notificationHub',
            options: HttpConnectionOptions(
              accessTokenFactory: () async => AuthSession.accessToken ?? '',
            ),
          )
          .withAutomaticReconnect()
          .build();
      // بعد رجوع النت نحدّث العداد عشان اللي فات وقت الانقطاع.
      connection.onreconnected(({connectionId}) => syncUnread());

      connection.on('ReceiveNotification', (args) {
        final m = _first(args);
        if (m == null) return;
        unread.value++;
        _notifications.add(RealtimeNotification(
          title: '${m['title'] ?? ''}',
          message: '${m['message'] ?? ''}',
          type: '${m['type'] ?? ''}',
          refId: _int(m['refId']),
          createdAt: DateTime.now(),
        ));
      });
      connection.on('ReceiveChatMessage', (args) {
        final m = _first(args);
        if (m == null) return;
        _chats.add(RealtimeChatMessage(
          id: _int(m['id']),
          conversationId: _int(m['conversationId']),
          senderId: _int(m['senderId']),
          text: '${m['text'] ?? ''}',
          createdAt: DateTime.tryParse('${m['createdAt']}')?.toLocal() ??
              DateTime.now(),
        ));
      });

      _connection = connection;
      unawaited(syncUnread());
      await connection.start();
    } catch (e) {
      debugPrint('RealtimeHub start failed: $e');
    } finally {
      _starting = false;
    }
  }

  Future<void> stop() async {
    final c = _connection;
    _connection = null;
    unread.value = 0;
    try {
      await c?.stop();
    } catch (_) {}
  }
}
