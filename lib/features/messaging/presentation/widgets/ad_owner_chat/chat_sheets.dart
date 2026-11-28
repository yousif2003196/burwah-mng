import 'package:flutter/material.dart';

import 'package:barwah_app/core/theme/app_colors.dart';

/// Bottom sheet listing the attachment options. Pops with one of
/// 'camera', 'image', 'video' or 'reply', or null when closed.
class ChatAttachSheet extends StatelessWidget {
  const ChatAttachSheet({super.key});

  @override
  Widget build(BuildContext context) => Directionality(
        textDirection: TextDirection.rtl,
        child: Container(
          padding: const EdgeInsets.fromLTRB(18, 10, 18, 26),
          decoration: BoxDecoration(
            color: AppColors.surface,
            borderRadius: const BorderRadius.vertical(top: Radius.circular(26)),
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Center(
                child: Container(
                  width: 44,
                  height: 5,
                  decoration: BoxDecoration(
                    color: AppColors.borderMedium,
                    borderRadius: BorderRadius.circular(3),
                  ),
                ),
              ),
              const SizedBox(height: 14),
              Row(
                children: [
                  Expanded(
                    child: Text('إرفاق في المحادثة',
                        style: TextStyle(
                            fontSize: 16,
                            fontWeight: FontWeight.w800,
                            color: AppColors.textPrimary)),
                  ),
                  IconButton(
                    onPressed: () => Navigator.pop(context),
                    icon: const Icon(Icons.close_rounded),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              Row(
                children: [
                  _AttachTile(
                    icon: Icons.photo_camera_outlined,
                    label: 'الكاميرا',
                    bg: AppColors.infoLight,
                    fg: AppColors.infoDark,
                    onTap: () => Navigator.pop(context, 'camera'),
                  ),
                  const SizedBox(width: 12),
                  _AttachTile(
                    icon: Icons.image_outlined,
                    label: 'صورة',
                    bg: AppColors.successLight,
                    fg: AppColors.successDark,
                    onTap: () => Navigator.pop(context, 'image'),
                  ),
                  const SizedBox(width: 12),
                  _AttachTile(
                    icon: Icons.videocam_outlined,
                    label: 'فيديو',
                    bg: AppColors.warningLight,
                    fg: AppColors.warningDark,
                    onTap: () => Navigator.pop(context, 'video'),
                  ),
                  const SizedBox(width: 12),
                  _AttachTile(
                    icon: Icons.quickreply_outlined,
                    label: 'رد جاهز',
                    bg: AppColors.surfaceLight,
                    fg: AppColors.ink,
                    onTap: () => Navigator.pop(context, 'reply'),
                  ),
                ],
              ),
              const SizedBox(height: 14),
              Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                decoration: BoxDecoration(
                  color: AppColors.surfaceMuted,
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Text(
                  'الحد الأقصى: صورة ٨ ميجا، وفيديو ٥٠ ميجا بمدة لا تتجاوز دقيقتين.',
                  style: TextStyle(
                      fontSize: 11,
                      height: 1.6,
                      color: AppColors.textSecondary),
                ),
              ),
            ],
          ),
        ),
      );
}

/// Bottom sheet listing [replies]. Pops with the chosen reply.
class ChatQuickRepliesSheet extends StatelessWidget {
  const ChatQuickRepliesSheet({super.key, required this.replies});

  final List<String> replies;

  @override
  Widget build(BuildContext context) => Directionality(
        textDirection: TextDirection.rtl,
        child: SafeArea(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(18, 0, 18, 8),
                child: Text('ردود جاهزة',
                    style: TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.w800,
                        color: AppColors.textPrimary)),
              ),
              for (final r in replies)
                ListTile(
                  leading: Icon(Icons.quickreply_outlined,
                      color: AppColors.textSecondary),
                  title: Text(r,
                      style: TextStyle(
                          fontSize: 13.5, color: AppColors.textPrimary)),
                  onTap: () => Navigator.pop(context, r),
                ),
              const SizedBox(height: 8),
            ],
          ),
        ),
      );
}

class _AttachTile extends StatelessWidget {
  const _AttachTile({
    required this.icon,
    required this.label,
    required this.bg,
    required this.fg,
    required this.onTap,
  });
  final IconData icon;
  final String label;
  final Color bg;
  final Color fg;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Expanded(
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(18),
          child: Container(
            padding: const EdgeInsets.fromLTRB(6, 16, 6, 12),
            decoration: BoxDecoration(
              color: AppColors.surfaceMuted,
              borderRadius: BorderRadius.circular(18),
            ),
            child: Column(
              children: [
                Container(
                  width: 52,
                  height: 52,
                  decoration: BoxDecoration(
                      color: bg, borderRadius: BorderRadius.circular(16)),
                  child: Icon(icon, size: 26, color: fg),
                ),
                const SizedBox(height: 8),
                Text(label,
                    style: TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w700,
                        color: AppColors.textPrimary)),
              ],
            ),
          ),
        ),
      );
}
