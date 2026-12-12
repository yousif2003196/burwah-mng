import 'package:flutter/material.dart';
import 'package:barwah_app/core/theme/app_colors.dart';

/// A chat with a customer, as the server lists it.
class ServerChat {
  ServerChat({
    required this.id,
    required this.kind,
    required this.refId,
    required this.name,
    required this.lastMessage,
    required this.at,
    required this.unread,
    required this.closed,
    this.lastFromMe = false,
    this.image,
    this.condition,
    this.otherSide,
  });

  final int id;
  final int kind;
  final int refId;
  final String name;
  final String lastMessage;
  final DateTime? at;
  final int unread;
  final bool closed;

  /// Whether the last message is mine (shown with a "You:" prefix).
  final bool lastFromMe;
  final String? image;

  /// new / used when the chat is about a product ad, otherwise null.
  final String? condition;

  /// seller / buyer when the other side is one of them, otherwise null.
  final String? otherSide;

  factory ServerChat.fromJson(Map<String, dynamic> j) => ServerChat(
        id: (j['id'] as num).toInt(),
        kind: (j['kind'] as num?)?.toInt() ?? 0,
        refId: (j['refId'] as num?)?.toInt() ?? 0,
        name: '${j['otherName'] ?? ''}'.trim(),
        lastMessage: '${j['lastMessage'] ?? ''}',
        at: _utc(j['lastMessageAt'])?.toLocal(),
        unread: (j['unread'] as num?)?.toInt() ?? 0,
        closed: j['closed'] == true,
        lastFromMe: j['lastFromMe'] == true,
        image: '${j['otherImage'] ?? ''}'.trim().isEmpty ? null : '${j['otherImage']}'.trim(),
        condition: j['condition'] as String?,
        otherSide: j['otherSide'] as String?,
      );

  /// The server sends times in UTC without a Z.
  static DateTime? _utc(Object? raw) {
    final t = '${raw ?? ''}'.trim();
    if (t.isEmpty || t == 'null') return null;
    final zoned = t.endsWith('Z') || RegExp(r'[+-]\d\d:?\d\d$').hasMatch(t);
    return DateTime.tryParse(zoned ? t : '${t}Z');
  }

  /// Color and icon for the conversation type (follow the light and dark theme
  /// colors).
  ({Color fg, Color bg, IconData icon}) get style => switch (kind) {
        8 => (fg: AppColors.dangerDark, bg: AppColors.dangerLight, icon: Icons.report_problem_rounded),
        1 => (fg: AppColors.infoDark, bg: AppColors.infoLight, icon: Icons.handyman_rounded),
        2 => (fg: AppColors.warningDark, bg: AppColors.warningLight, icon: Icons.receipt_long_rounded),
        3 => (fg: AppColors.warningDark, bg: AppColors.warningLight, icon: Icons.delivery_dining_rounded),
        7 => (fg: AppColors.warningDark, bg: AppColors.warningLight, icon: Icons.directions_car_rounded),
        4 => (fg: AppColors.successDark, bg: AppColors.successLight, icon: Icons.sell_rounded),
        5 => (fg: AppColors.successDark, bg: AppColors.successLight, icon: Icons.gavel_rounded),
        6 => (fg: AppColors.successDark, bg: AppColors.successLight, icon: Icons.handshake_rounded),
        9 => (fg: AppColors.purple, bg: AppColors.surfaceHighlight, icon: Icons.support_agent_rounded),
        _ => (fg: AppColors.ink, bg: AppColors.surfaceHighlight, icon: Icons.chat_rounded),
      };

  /// Whether this chat belongs under the conversations filter [key].
  bool matchesFilter(String key) => switch (key) {
        'unread' => unread > 0,
        'complaints' => kind == 8,
        'requests' => const {1, 2, 3, 7}.contains(kind),
        'ads' => const {4, 5, 6}.contains(kind),
        'direct' => kind == 9,
        'supervisors' => false,
        _ => true,
      };

  String kindLabel(bool arabic) => switch (kind) {
        1 => arabic ? 'طلب خدمة' : 'Service',
        2 => arabic ? 'طلب' : 'Order',
        3 => arabic ? 'توصيل' : 'Delivery',
        4 => arabic ? 'مراجعة إعلان' : 'Ad review',
        5 => arabic ? 'مزاد' : 'Auction',
        6 => arabic ? 'صفقة' : 'Deal',
        7 => arabic ? 'طلب وصلني' : 'Wasalny request',
        8 => arabic ? 'شكوى' : 'Complaint',
        9 => arabic ? 'محادثة مباشرة' : 'Direct',
        _ => arabic ? 'محادثة' : 'Chat',
      };
}
