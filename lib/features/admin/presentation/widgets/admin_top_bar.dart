import 'package:flutter/material.dart';
import 'package:barwah_app/core/widgets/motion.dart';
import 'package:barwah_app/core/theme/app_colors.dart';
import 'package:barwah_app/core/theme/floating_bar.dart';
import 'package:barwah_app/features/admin/presentation/utils/admin_text.dart';
import 'package:barwah_app/core/widgets/motion_icon.dart';
import 'package:barwah_app/core/widgets/switch_section_button.dart';

/// Top bar: account avatar + title + bell. The old Admin / PUSE switch row is
/// shown only when [onSystemChanged] is given (the admin shell no longer
/// passes it: the account is one system with five tabs).
class AdminTopBar extends StatelessWidget {
  final String title;
  final int system; // 0 = Admin, 1 = PUSE (legacy switch only)
  final ValueChanged<int>? onSystemChanged;
  final VoidCallback onProfile;
  final VoidCallback onLogout;
  final VoidCallback onNotifications;
  final int unread;

  /// Returns to the section picker.
  final VoidCallback? onSwitchSection;

  const AdminTopBar({
    super.key,
    required this.title,
    this.system = 0,
    this.onSystemChanged,
    required this.onProfile,
    required this.onLogout,
    required this.onNotifications,
    this.unread = 0,
    this.onSwitchSection,
  });

  /// Height without the legacy switch row.
  static const double height = 56 + 2 * FloatingBarFrame.verticalGap;

  /// Height with the legacy Admin / PUSE switch row.
  static const double heightWithSwitch =
      56 + 56 + 2 * FloatingBarFrame.verticalGap;

  @override
  Widget build(BuildContext context) {
    return FloatingBarFrame(
      radius: 26,
      child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            SizedBox(
              height: 56,
              child: Row(
                children: [
                  const SizedBox(width: 10),
                  PopupMenuButton<int>(
                    tooltip: adminText(context, ar: 'الحساب', en: 'Account'),
                    onSelected: (value) =>
                        value == 0 ? onProfile() : onLogout(),
                    itemBuilder: (_) => [
                      PopupMenuItem(
                        value: 0,
                        child: Text(adminText(context,
                            ar: 'الملف الشخصي', en: 'Profile')),
                      ),
                      PopupMenuItem(
                        value: 1,
                        child: Text(adminText(context,
                            ar: 'تسجيل الخروج', en: 'Log out')),
                      ),
                    ],
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Stack(
                          clipBehavior: Clip.none,
                          children: [
                            CircleAvatar(
                              radius: 17,
                              backgroundColor: AppColors.primaryDark,
                              child: MotionIcon(Icons.person_outline,
                                  color: Colors.white, size: 19),
                            ),
                            PositionedDirectional(
                              bottom: -1,
                              end: -1,
                              child: Container(
                                width: 10,
                                height: 10,
                                decoration: BoxDecoration(
                                  color: AppColors.success,
                                  shape: BoxShape.circle,
                                  border: Border.all(
                                      color: Colors.white, width: 1.5),
                                ),
                              ),
                            ),
                          ],
                        ),
                        MotionIcon(Icons.keyboard_arrow_down,
                            size: 18, color: AppColors.textSecondary),
                      ],
                    ),
                  ),
                  Expanded(
                    child: Center(
                      child: Text(
                        title,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.bold,
                          color: AppColors.ink,
                        ),
                      ),
                    ),
                  ),
                  if (onSwitchSection != null)
                    SwitchSectionButton(onPressed: onSwitchSection!),
                  IconButton(
                    tooltip: adminText(context,
                        ar: 'الإشعارات', en: 'Notifications'),
                    onPressed: onNotifications,
                    icon: Stack(
                      clipBehavior: Clip.none,
                      children: [
                        MotionIcon(Icons.notifications_none_outlined,
                            color: AppColors.ink),
                        if (unread > 0)
                          PositionedDirectional(
                            top: -5,
                            end: -6,
                            child: Container(
                              padding: const EdgeInsets.symmetric(
                                  horizontal: 4, vertical: 1),
                              decoration: BoxDecoration(
                                color: AppColors.danger,
                                borderRadius: BorderRadius.circular(8),
                              ),
                              child: CountText(
                                '$unread',
                                style: const TextStyle(
                                  color: Colors.white,
                                  fontSize: 8.5,
                                  fontWeight: FontWeight.bold,
                                ),
                              ),
                            ),
                          ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 4),
                ],
              ),
            ),
            if (onSystemChanged != null)
              SizedBox(
                height: 56,
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(16, 0, 16, 10),
                  child: _SystemSwitch(
                    selected: system,
                    onChanged: onSystemChanged!,
                  ),
                ),
              ),
          ],
        ),
    );
  }
}

class _SystemSwitch extends StatelessWidget {
  final int selected;
  final ValueChanged<int> onChanged;

  const _SystemSwitch({required this.selected, required this.onChanged});

  @override
  Widget build(BuildContext context) {
    final labels = [
      adminText(context, ar: 'الإدارة (Admin)', en: 'Admin'),
      adminText(context, ar: 'السوق (PUSE)', en: 'Market (PUSE)'),
    ];
    return Container(
      padding: const EdgeInsets.all(3),
      decoration: BoxDecoration(
        color: AppColors.surfaceLight,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: AppColors.cardBorder),
      ),
      child: Row(
        children: [
          for (var i = 0; i < labels.length; i++)
            Expanded(
              child: InkWell(
                borderRadius: BorderRadius.circular(10),
                onTap: () => onChanged(i),
                child: AnimatedContainer(
                  duration: const Duration(milliseconds: 180),
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    color: i == selected ? AppColors.surface : Colors.transparent,
                    borderRadius: BorderRadius.circular(10),
                    boxShadow: i == selected
                        ? [
                            BoxShadow(
                              color: Colors.black.withValues(alpha: 0.06),
                              blurRadius: 4,
                            ),
                          ]
                        : null,
                  ),
                  child: Text(
                    labels[i],
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 12,
                      fontWeight:
                          i == selected ? FontWeight.bold : FontWeight.w500,
                      color: i == selected
                          ? AppColors.ink
                          : AppColors.textSecondary,
                    ),
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}
