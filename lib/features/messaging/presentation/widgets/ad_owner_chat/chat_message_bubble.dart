import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';

import 'package:barwah_app/core/theme/app_colors.dart';
import 'package:barwah_app/features/messaging/presentation/widgets/ad_owner_chat/chat_message.dart';
import 'package:barwah_app/features/messaging/presentation/widgets/chat_media.dart';

/// A single chat bubble: text, image, video or voice, with its time and (for
/// my own messages) the sent/read ticks.
class ChatMessageBubble extends StatelessWidget {
  const ChatMessageBubble({
    super.key,
    required this.message,
    required this.read,
    this.tail = true,
  });

  final ChatMessage message;

  /// Whether the other side has read this message (only shown for mine).
  final bool read;

  /// False when the next message is grouped with this one, so the bubble
  /// has no tail and a smaller gap below it.
  final bool tail;

  @override
  Widget build(BuildContext context) {
    final m = message;
    final navy = AppColors.primaryDark;
    final fg = m.mine ? Colors.white : AppColors.textPrimary;
    final hasMedia = m.imageUrl != null || m.videoUrl != null;
    final Widget content;
    if (m.isLocation) {
      content = _LocationCard(
          latitude: m.latitude!, longitude: m.longitude!, mine: m.mine);
    } else if (m.audioUrl != null) {
      content =
          VoiceMessageView(url: m.audioUrl!, seconds: m.seconds, mine: m.mine);
    } else if (m.imageUrl != null) {
      content = Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          GestureDetector(
            onTap: () => Navigator.of(context).push(MaterialPageRoute(
                builder: (_) => ChatImageViewer(url: m.imageUrl!))),
            child: ClipRRect(
              borderRadius: BorderRadius.circular(10),
              child: Image.network(
                m.imageUrl!,
                width: 220,
                height: 220,
                fit: BoxFit.cover,
                loadingBuilder: (_, child, p) => p == null
                    ? child
                    : const SizedBox(
                        width: 220,
                        height: 220,
                        child: Center(child: CircularProgressIndicator())),
                errorBuilder: (_, __, ___) => const SizedBox(
                    width: 220,
                    height: 120,
                    child: Icon(Icons.broken_image_outlined)),
              ),
            ),
          ),
          if (m.text.isNotEmpty) ...[
            const SizedBox(height: 6),
            Text(m.text, style: TextStyle(color: fg, height: 1.5)),
          ],
        ],
      );
    } else if (m.videoUrl != null) {
      content = Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          GestureDetector(
            onTap: () => Navigator.of(context).push(MaterialPageRoute(
                builder: (_) => ChatVideoPlayerScreen(url: m.videoUrl!))),
            child: Container(
              width: 220,
              height: 140,
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(10),
                gradient: LinearGradient(
                  begin: Alignment.topRight,
                  end: Alignment.bottomLeft,
                  colors: [AppColors.primaryDark.withValues(alpha: 0.78), AppColors.primaryDark],
                ),
              ),
              child: Stack(
                alignment: Alignment.center,
                children: [
                  Container(
                    width: 52,
                    height: 52,
                    decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        color: Colors.white.withValues(alpha: 0.92)),
                    child: Icon(Icons.play_arrow_rounded,
                        size: 34, color: navy),
                  ),
                  if (m.seconds > 0)
                    Positioned(
                      bottom: 8,
                      left: 8,
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                            horizontal: 8, vertical: 2),
                        decoration: BoxDecoration(
                          color: Colors.black54,
                          borderRadius: BorderRadius.circular(99),
                        ),
                        child: Text(formatChatDuration(m.seconds),
                            style: const TextStyle(
                                color: Colors.white,
                                fontSize: 10,
                                fontWeight: FontWeight.w700)),
                      ),
                    ),
                ],
              ),
            ),
          ),
          if (m.text.isNotEmpty) ...[
            const SizedBox(height: 6),
            Text(m.text, style: TextStyle(color: fg, height: 1.5)),
          ],
        ],
      );
    } else {
      content = Text(m.text, style: TextStyle(color: fg, height: 1.55));
    }

    final t =
        '${m.at.hour.toString().padLeft(2, '0')}:${m.at.minute.toString().padLeft(2, '0')}';
    const r = Radius.circular(18);
    const small = Radius.circular(5);
    // RTL: my messages on the right, the other side on the left.
    return Align(
      alignment: m.mine ? Alignment.centerRight : Alignment.centerLeft,
      child: Container(
        margin: EdgeInsets.only(bottom: tail ? 8 : 3),
        padding: EdgeInsets.fromLTRB(
            hasMedia ? 5 : 12, hasMedia ? 5 : 8, hasMedia ? 5 : 12, 5),
        constraints:
            BoxConstraints(maxWidth: MediaQuery.of(context).size.width * 0.78),
        decoration: BoxDecoration(
          color: m.mine ? navy : AppColors.surface,
          borderRadius: BorderRadius.only(
            topLeft: r,
            topRight: r,
            bottomRight: m.mine && tail ? small : r,
            bottomLeft: !m.mine && tail ? small : r,
          ),
          border: m.mine ? null : Border.all(color: AppColors.cardBorder),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.end,
          mainAxisSize: MainAxisSize.min,
          children: [
            Align(alignment: AlignmentDirectional.centerStart, child: content),
            const SizedBox(height: 2),
            Padding(
              padding: EdgeInsets.symmetric(horizontal: hasMedia ? 4 : 0),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(t,
                      style: TextStyle(
                          fontSize: 10,
                          color: m.mine ? Colors.white70 : AppColors.textMuted)),
                  if (m.mine) ...[
                    const SizedBox(width: 3),
                    // One tick = sent, two light ticks = read.
                    Icon(read ? Icons.done_all_rounded : Icons.done_rounded,
                        size: 14,
                        color: read ? const Color(0xFF7DD3FC) : Colors.white70),
                  ],
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// A location a user shared once in the chat: tap to open it in the maps app.
class _LocationCard extends StatelessWidget {
  const _LocationCard(
      {required this.latitude, required this.longitude, required this.mine});

  final double latitude;
  final double longitude;
  final bool mine;

  Future<void> _open(BuildContext context) async {
    final arabic = Localizations.localeOf(context).languageCode == 'ar';
    final messenger = ScaffoldMessenger.of(context);
    final web = Uri.parse(
        'https://www.google.com/maps/search/?api=1&query=$latitude,$longitude');
    var opened = false;
    try {
      opened = await launchUrl(web, mode: LaunchMode.externalApplication);
    } catch (_) {
      opened = false;
    }
    if (!opened) {
      messenger.showSnackBar(SnackBar(
          content: Text(arabic ? 'معرفناش نفتح الخريطة' : "Couldn't open the map")));
    }
  }

  @override
  Widget build(BuildContext context) {
    final arabic = Localizations.localeOf(context).languageCode == 'ar';
    final fg = mine ? Colors.white : AppColors.textPrimary;
    final sub = mine ? Colors.white70 : AppColors.textSecondary;
    return InkWell(
      borderRadius: BorderRadius.circular(12),
      onTap: () => _open(context),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 2),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(Icons.location_on_rounded,
                color: mine ? Colors.white : Colors.redAccent, size: 30),
            const SizedBox(width: 8),
            Flexible(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(arabic ? '📍 موقع حالي' : '📍 Current location',
                      style: TextStyle(color: fg, fontWeight: FontWeight.w800)),
                  const SizedBox(height: 2),
                  Text(
                      arabic
                          ? 'اضغط عشان تفتحه على الخريطة'
                          : 'Tap to open it on the map',
                      style: TextStyle(color: sub, fontSize: 12)),
                ],
              ),
            ),
            const SizedBox(width: 6),
            Icon(Icons.open_in_new_rounded, size: 16, color: sub),
          ],
        ),
      ),
    );
  }
}
