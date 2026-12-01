import 'package:flutter/material.dart';

import 'package:barwah_app/core/theme/app_colors.dart';

/// App bar title: the other side's avatar initial and name, plus the chat's
/// open/closed state and optional [subtitle].
class ChatAppBarTitle extends StatelessWidget {
  const ChatAppBarTitle({
    super.key,
    required this.name,
    required this.closed,
    this.subtitle,
  });

  final String name;
  final bool closed;
  final String? subtitle;

  @override
  Widget build(BuildContext context) {
    final initial = name.trim().isEmpty ? '؟' : name.trim().characters.first;
    return Row(
      children: [
        CircleAvatar(
          radius: 19,
          backgroundColor: AppColors.surfaceHighlight,
          child: Text(initial,
              style: TextStyle(
                  color: AppColors.ink,
                  fontWeight: FontWeight.w800,
                  fontSize: 15)),
        ),
        const SizedBox(width: 10),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(name,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                      fontSize: 14.5,
                      fontWeight: FontWeight.w800,
                      color: AppColors.ink)),
              const SizedBox(height: 1),
              Row(
                children: [
                  if (closed)
                    Icon(Icons.lock_outline_rounded,
                        size: 12, color: AppColors.textMuted)
                  else
                    Container(
                      width: 7,
                      height: 7,
                      decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          color: AppColors.success),
                    ),
                  const SizedBox(width: 4),
                  Flexible(
                    child: Text(
                      [
                        closed ? 'مقفولة' : 'مفتوحة',
                        if ((subtitle ?? '').isNotEmpty) subtitle!,
                      ].join(' • '),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                          fontSize: 11,
                          fontWeight: FontWeight.w600,
                          color: closed
                              ? AppColors.textMuted
                              : AppColors.successDark),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ],
    );
  }
}

/// Card above the thread with the ad (or request) the chat is about.
class ChatContextCard extends StatelessWidget {
  const ChatContextCard({super.key, required this.title, this.subtitle});

  final String title;
  final String? subtitle;

  @override
  Widget build(BuildContext context) => Container(
        width: double.infinity,
        margin: const EdgeInsets.fromLTRB(12, 10, 12, 0),
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
        decoration: BoxDecoration(
          color: AppColors.surface,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: AppColors.cardBorder),
        ),
        child: Row(
          children: [
            Container(
              width: 36,
              height: 36,
              decoration: BoxDecoration(
                color: AppColors.surfaceHighlight,
                borderRadius: BorderRadius.circular(10),
              ),
              child: Icon(Icons.sell_outlined, size: 20, color: AppColors.ink),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(title,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                          fontSize: 13,
                          fontWeight: FontWeight.w700,
                          color: AppColors.textPrimary)),
                  if ((subtitle ?? '').isNotEmpty)
                    Text(subtitle!,
                        style: TextStyle(
                            fontSize: 11, color: AppColors.textMuted)),
                ],
              ),
            ),
          ],
        ),
      );
}

/// Placeholder shown before the first message.
class ChatEmptyThread extends StatelessWidget {
  const ChatEmptyThread({super.key, required this.headline});

  final String headline;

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
                child: Icon(Icons.chat_bubble_outline_rounded,
                    size: 30, color: AppColors.ink),
              ),
              const SizedBox(height: 12),
              Text(
                headline,
                textAlign: TextAlign.center,
                style: TextStyle(
                    color: AppColors.textPrimary,
                    fontWeight: FontWeight.w700,
                    fontSize: 14),
              ),
              const SizedBox(height: 4),
              Text('اكتب رسالة أو اختار رد جاهز من تحت',
                  style:
                      TextStyle(color: AppColors.textSecondary, fontSize: 12)),
            ],
          ),
        ),
      );
}

/// Day label between messages from different days.
class ChatDaySeparator extends StatelessWidget {
  const ChatDaySeparator({super.key, required this.label});

  final String label;

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.symmetric(vertical: 10),
        child: Center(
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 3),
            decoration: BoxDecoration(
              color: AppColors.surfaceHighlight,
              borderRadius: BorderRadius.circular(99),
            ),
            child: Text(label,
                style: TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.w700,
                    color: AppColors.textSecondary)),
          ),
        ),
      );
}
