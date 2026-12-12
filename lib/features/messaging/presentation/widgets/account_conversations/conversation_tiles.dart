import 'package:flutter/material.dart';

import 'package:barwah_app/core/theme/app_colors.dart';
import 'package:barwah_app/core/widgets/motion.dart';
import 'package:barwah_app/core/widgets/motion_icon.dart';
import 'package:barwah_app/features/messaging/domain/entities/chat_account.dart';
import 'package:barwah_app/features/messaging/domain/entities/conversation.dart';
import 'package:barwah_app/features/messaging/presentation/screens/ad_owner_chat_screen.dart';
import 'package:barwah_app/features/messaging/presentation/screens/conversation_thread_screen.dart';
import 'package:barwah_app/features/messaging/presentation/widgets/account_conversations/server_chat.dart';

bool _isArabic(BuildContext context) =>
    Localizations.localeOf(context).languageCode == 'ar';

/// A server chat row: avatar with the chat type, name, time, type label and
/// the last message. Opens the chat and calls [onClosed] when it is popped.
class ServerChatTile extends StatelessWidget {
  const ServerChatTile({super.key, required this.chat, required this.onClosed, this.badge});

  final ServerChat chat;
  final VoidCallback onClosed;

  /// Shown next to the name (e.g. the product's condition).
  final Widget? badge;

  @override
  Widget build(BuildContext context) {
    final isArabic = _isArabic(context);
    final name =
        chat.name.isEmpty ? (isArabic ? 'عميل' : 'Customer') : chat.name;
    final initials = name.trim().isEmpty
        ? '؟'
        : name.trim().split(RegExp(r'\s+')).take(2).map((w) => w.characters.first).join();
    final kind = chat.kindLabel(isArabic);
    final style = chat.style;
    final preview = _previewIcon(chat.lastMessage);
    final cleanLast = preview == null
        ? chat.lastMessage
        : chat.lastMessage.characters.skip(1).toString().trim();
    final last = chat.lastMessage.isEmpty
        ? (isArabic ? 'ابدأ المحادثة' : 'Start the conversation')
        : '${chat.lastFromMe ? (isArabic ? 'أنت: ' : 'You: ') : ''}$cleanLast';
    final hot = chat.unread > 0 && !chat.closed;
    final muted = chat.closed;
    return InkWell(
      onTap: () async {
        await Navigator.of(context).push<void>(
          MaterialPageRoute(
            builder: (_) => AdOwnerChatScreen(
              adId: chat.refId,
              conversationId: chat.id,
              title: name,
              subtitle: kind,
            ),
          ),
        );
        onClosed();
      },
      child: Padding(
        padding: const EdgeInsets.fromLTRB(11, 10, 11, 10),
        child: Row(
          children: [
            SizedBox(
              width: 46,
              height: 46,
              child: Stack(
                clipBehavior: Clip.none,
                children: [
                  CircleAvatar(
                    radius: 23,
                    backgroundColor:
                        muted ? AppColors.surfaceLight : style.bg,
                    backgroundImage: chat.image == null
                        ? null
                        : NetworkImage(chat.image!),
                    child: chat.image != null
                        ? null
                        : Text(initials,
                            style: TextStyle(
                                color: muted ? AppColors.textMuted : style.fg,
                                fontWeight: FontWeight.w800,
                                fontSize: 14)),
                  ),
                  PositionedDirectional(
                    bottom: -2,
                    end: -2,
                    child: Container(
                      width: 19,
                      height: 19,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        color: muted ? AppColors.textMuted : style.fg,
                        border: Border.all(color: AppColors.surface, width: 2),
                      ),
                      child: Icon(muted ? Icons.lock_rounded : style.icon,
                          size: 10, color: AppColors.surface),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 11),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          name,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontWeight: hot ? FontWeight.w800 : FontWeight.w700,
                            fontSize: 14,
                            color: muted
                                ? AppColors.textSecondary
                                : AppColors.textPrimary,
                          ),
                        ),
                      ),
                      if (badge != null) ...[const SizedBox(width: 6), badge!],
                      const SizedBox(width: 6),
                      Text(_timeLabel(chat.at, isArabic),
                          style: TextStyle(
                              fontSize: 10.5,
                              fontWeight: hot ? FontWeight.w800 : FontWeight.w500,
                              color: hot ? AppColors.infoDark : AppColors.textMuted)),
                    ],
                  ),
                  const SizedBox(height: 2),
                  Text(
                    muted ? '${isArabic ? 'مقفولة' : 'Closed'} • $kind' : kind,
                    style: TextStyle(
                        fontSize: 10.5,
                        fontWeight: FontWeight.w700,
                        color: muted ? AppColors.textMuted : style.fg),
                  ),
                  const SizedBox(height: 2),
                  Row(
                    children: [
                      if (preview != null) ...[
                        Icon(preview,
                            size: 14,
                            color: hot ? AppColors.textPrimary : AppColors.textSecondary),
                        const SizedBox(width: 4),
                      ],
                      Expanded(
                        child: Text(
                          last,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontSize: 12.5,
                            color: hot
                                ? AppColors.textPrimary
                                : AppColors.textSecondary,
                            fontWeight: hot ? FontWeight.w600 : FontWeight.w400,
                          ),
                        ),
                      ),
                      if (chat.unread > 0) ...[
                        const SizedBox(width: 6),
                        ConversationUnreadPill(count: chat.unread),
                      ],
                    ],
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  static IconData? _previewIcon(String last) {
    if (last.startsWith('🎤')) return Icons.mic_rounded;
    if (last.startsWith('📷')) return Icons.photo_camera_outlined;
    if (last.startsWith('🎥')) return Icons.videocam_outlined;
    return null;
  }

  static String _timeLabel(DateTime? at, bool isArabic) {
    if (at == null) return '';
    final now = DateTime.now();
    final sameDay =
        at.year == now.year && at.month == now.month && at.day == now.day;
    if (sameDay) {
      return '${at.hour.toString().padLeft(2, '0')}:${at.minute.toString().padLeft(2, '0')}';
    }
    if (now.difference(at).inDays < 2) return isArabic ? 'امبارح' : 'Yesterday';
    return '${at.day}/${at.month}';
  }
}

/// A local (demo) conversation row. Opens the thread and calls [onClosed]
/// when it is popped.
class LocalConversationTile extends StatelessWidget {
  const LocalConversationTile({
    super.key,
    required this.conversation,
    required this.accountId,
    required this.onClosed,
  });

  final Conversation conversation;
  final String accountId;
  final VoidCallback onClosed;

  @override
  Widget build(BuildContext context) {
    final isArabic = _isArabic(context);
    final other = conversation.participants.firstWhere(
      (id) => id != accountId,
      orElse: () => accountId,
    );
    final name = chatAccountName(other, isArabic);
    final latest = conversation.messages.isEmpty
        ? (isArabic ? 'ابدأ المحادثة' : 'Start the conversation')
        : conversation.messages.last.body;
    final unread = conversation.messages
        .where((message) =>
            message.senderId != accountId &&
            !message.readBy.contains(accountId))
        .length;
    return InkWell(
      onTap: () async {
        await Navigator.of(context).push<void>(
          MaterialPageRoute(
            builder: (_) => ConversationThreadScreen(
              conversationId: conversation.id,
              accountId: accountId,
              title: name,
            ),
          ),
        );
        onClosed();
      },
      child: Padding(
        padding: const EdgeInsets.all(11),
        child: Row(
          children: [
            CircleAvatar(
              radius: 22,
              backgroundColor: AppColors.surfaceLight,
              child: MotionIcon(_accountIcon(other), color: AppColors.ink),
            ),
            const SizedBox(width: 11),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(name,
                      style: TextStyle(
                          fontWeight: FontWeight.w800,
                          fontSize: 14,
                          color: AppColors.textPrimary)),
                  const SizedBox(height: 3),
                  Text(
                    '${conversation.requestId.isEmpty ? '' : '${conversation.requestId} · '}$latest',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                        fontSize: 12.5, color: AppColors.textSecondary),
                  ),
                ],
              ),
            ),
            if (unread > 0) ConversationUnreadPill(count: unread),
          ],
        ),
      ),
    );
  }

  static IconData _accountIcon(String id) => switch (id) {
        'finance' => Icons.account_balance_outlined,
        'merchant' => Icons.storefront_outlined,
        'products' => Icons.inventory_2_outlined,
        'wasalny' => Icons.local_shipping_outlined,
        'services' => Icons.support_agent_outlined,
        'admin' => Icons.shield_outlined,
        _ => Icons.supervisor_account_outlined,
      };
}

class ConversationUnreadPill extends StatelessWidget {
  const ConversationUnreadPill({super.key, required this.count});

  final int count;

  @override
  Widget build(BuildContext context) => Container(
        constraints: const BoxConstraints(minWidth: 20, minHeight: 20),
        padding: const EdgeInsets.symmetric(horizontal: 6),
        alignment: Alignment.center,
        decoration: BoxDecoration(
            color: AppColors.primaryDark,
            borderRadius: const BorderRadius.all(Radius.circular(99))),
        child: CountText(count > 99 ? '99+' : '$count',
            style: const TextStyle(
                color: Colors.white,
                fontSize: 10.5,
                fontWeight: FontWeight.w800)),
      );
}

/// A group of conversations in one card with thin dividers.
class ConversationsGroup extends StatelessWidget {
  const ConversationsGroup({super.key, required this.tiles});

  final List<Widget> tiles;

  @override
  Widget build(BuildContext context) => Container(
        decoration: BoxDecoration(
          color: AppColors.surface,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: AppColors.cardBorder),
        ),
        clipBehavior: Clip.antiAlias,
        child: Column(
          children: [
            for (var i = 0; i < tiles.length; i++) ...[
              if (i > 0)
                Divider(
                    height: 1,
                    thickness: 1,
                    indent: 66,
                    color: AppColors.borderLight),
              tiles[i],
            ],
          ],
        ),
      );
}

class ConversationsSectionLabel extends StatelessWidget {
  const ConversationsSectionLabel({
    super.key,
    required this.text,
    required this.icon,
    required this.color,
  });

  final String text;
  final IconData? icon;
  final Color color;

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.fromLTRB(6, 0, 6, 7),
        child: Row(
          children: [
            if (icon != null) ...[
              Icon(icon, size: 15, color: color),
              const SizedBox(width: 5),
            ],
            Text(text,
                style: TextStyle(
                    fontSize: 12, fontWeight: FontWeight.w800, color: color)),
          ],
        ),
      );
}

class ConversationsEmptyState extends StatelessWidget {
  const ConversationsEmptyState({
    super.key,
    required this.icon,
    required this.text,
  });

  final IconData icon;
  final String text;

  @override
  Widget build(BuildContext context) => Center(
        child: Padding(
          padding: const EdgeInsets.all(28),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: 64,
                height: 64,
                decoration: BoxDecoration(
                  color: AppColors.surfaceHighlight,
                  borderRadius: BorderRadius.circular(20),
                ),
                child: MotionIcon(icon, size: 30, color: AppColors.ink),
              ),
              const SizedBox(height: 12),
              Text(text,
                  textAlign: TextAlign.center,
                  style: TextStyle(
                      color: AppColors.textSecondary, height: 1.6)),
            ],
          ),
        ),
      );
}
