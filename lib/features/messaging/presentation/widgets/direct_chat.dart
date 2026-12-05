import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';

import 'package:barwah_app/core/di/injection_container.dart';
import 'package:barwah_app/core/network/api_consumer.dart';
import 'package:barwah_app/features/messaging/presentation/screens/ad_owner_chat_screen.dart';

/// Opens (or reuses) a direct chat with [userId] on the server
/// (`api/Chat/open`, kind 9 = supervisor direct) and shows it. Used by the
/// couriers supervisor (with a courier) and the traffic manager (with a
/// supervisor).
Future<void> openDirectChat(
  BuildContext context, {
  required int userId,
  required String title,
  String? subtitle,
}) async {
  final arabic = Localizations.localeOf(context).languageCode == 'ar';
  int? id;
  try {
    final response = await sl<ApiConsumer>(instanceName: 'berwah').post<Object>(
      'api/Chat/open',
      data: {'kind': 9, 'refId': 0, 'otherUserId': userId},
    );
    final body = response.data;
    final data = body is Map ? body['data'] : null;
    if (data is Map && data['id'] is num) id = (data['id'] as num).toInt();
  } catch (_) {
    id = null;
  }
  if (!context.mounted) return;
  if (id == null) {
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(
      content: Text(arabic ? 'تعذر فتح المحادثة، حاول مرة أخرى' : 'Could not open the chat, try again'),
    ));
    return;
  }
  await Navigator.of(context).push<void>(MaterialPageRoute(
    builder: (_) => AdOwnerChatScreen(adId: 0, conversationId: id, title: title, subtitle: subtitle),
  ));
}

/// Calls a phone number with the dialer.
Future<void> callPhone(BuildContext context, String phone) async {
  final number = phone.replaceAll(RegExp(r'[^0-9+]'), '');
  if (number.isEmpty) return;
  final ok = await launchUrl(Uri(scheme: 'tel', path: number));
  if (!ok && context.mounted) {
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(number)));
  }
}
