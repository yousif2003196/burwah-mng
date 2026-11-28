import 'package:flutter/material.dart';
import 'package:barwah_app/core/localization/app_locale_controller.dart';
import 'package:barwah_app/core/theme/app_colors.dart';
import 'package:barwah_app/core/theme/app_theme_switcher.dart';
import 'package:barwah_app/core/widgets/motion_icon.dart';
import 'package:barwah_app/features/head_supervisor/domain/entities/boss_profile.dart';
import 'package:barwah_app/features/head_supervisor/domain/entities/boss_status.dart';
import 'package:barwah_app/features/head_supervisor/presentation/utils/boss_formatters.dart';
import 'package:barwah_app/features/head_supervisor/presentation/widgets/profile/profile_cards.dart';

class ProfileAuditCard extends StatelessWidget {
  final List<BossAuditLog> logs;
  final VoidCallback onViewAll;
  const ProfileAuditCard({super.key, required this.logs, required this.onViewAll});

  @override
  Widget build(BuildContext context) => ProfileWhiteCard(
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Row(children: [
            const Spacer(),
            Text(profileText(context, 'آخر إجراءاتك', 'Your recent actions'),
                style: TextStyle(
                    fontSize: 12, fontWeight: FontWeight.bold, color: AppColors.ink)),
            const SizedBox(width: 6),
            MotionIcon(Icons.receipt_long_outlined,
                size: 17, color: AppColors.infoDark),
          ]),
          const SizedBox(height: 10),
          if (logs.isEmpty)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 12),
              child: Text(
                  profileText(context, 'لسه مفيش إجراءات مسجلة باسمك.',
                      'No actions recorded under your account yet.'),
                  textAlign: TextAlign.center,
                  style: TextStyle(fontSize: 10, color: AppColors.textSecondary)),
            )
          else ...[
            for (final log in logs.take(4)) ...[
              ProfileAuditEntryTile(log: log),
              const SizedBox(height: 7),
            ],
            SizedBox(
                height: 34,
                child: TextButton.icon(
                  onPressed: onViewAll,
                  icon: const MotionIcon(Icons.arrow_back, size: 15),
                  label: Text(
                      profileText(
                          context,
                          'عرض كل إجراءاتك',
                          'View all your actions'),
                      style: const TextStyle(
                          fontSize: 9, fontWeight: FontWeight.bold)),
                  style: TextButton.styleFrom(
                      backgroundColor: AppColors.surfaceHighlight,
                      foregroundColor: AppColors.ink,
                      shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(9))),
                ),
              ),
          ],
        ]),
      );
}

class ProfileSecurityCard extends StatelessWidget {
  final BossSecuritySettings settings;
  final bool busy;
  final VoidCallback onChangePassword;
  final VoidCallback onEndOtherSessions;
  const ProfileSecurityCard({
    super.key,
    required this.settings,
    required this.busy,
    required this.onChangePassword,
    required this.onEndOtherSessions,
  });

  @override
  Widget build(BuildContext context) {
    final changed = settings.lastPasswordChange;
    final changedText = changed == null
        ? '—'
        : '${changed.day.toString().padLeft(2, '0')}/${changed.month.toString().padLeft(2, '0')}/${changed.year}';
    Widget action(String ar, String en, IconData icon, VoidCallback onTap) => Expanded(
          child: OutlinedButton.icon(
            onPressed: busy ? null : onTap,
            icon: MotionIcon(icon, size: 15),
            label: Text(profileText(context, ar, en), style: const TextStyle(fontSize: 10)),
            style: OutlinedButton.styleFrom(
              padding: const EdgeInsets.symmetric(vertical: 10),
              side: BorderSide(color: AppColors.cardBorder),
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(11)),
            ),
          ),
        );
    return ProfileWhiteCard(
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Text(profileText(context, 'الأمان', 'Security'),
            textAlign: TextAlign.right,
            style: TextStyle(
                fontSize: 13, fontWeight: FontWeight.bold, color: AppColors.ink)),
        const SizedBox(height: 10),
        ProfileSecurityRow(
            icon: Icons.devices_outlined,
            title: profileText(context, 'الأجهزة الداخلة على حسابك',
                'Devices signed in'),
            subtitle: profileText(context, 'كل جهاز عامل دخول دلوقتي، ومنهم الجهاز ده',
                'Every device signed in now, including this one'),
            status: '${settings.activeSessionsCount}'),
        const SizedBox(height: 7),
        ProfileSecurityRow(
            icon: Icons.password_outlined,
            title: profileText(context, 'آخر تغيير لكلمة المرور', 'Last password change'),
            subtitle: profileText(context, 'تغيير كلمة المرور بيخرّج الأجهزة التانية',
                'Changing it signs out your other devices'),
            status: changedText),
        const SizedBox(height: 10),
        Row(children: [
          action('خروج من باقي الأجهزة', 'Sign out other devices', Icons.logout, onEndOtherSessions),
          const SizedBox(width: 8),
          action('تغيير كلمة المرور', 'Change password', Icons.lock_reset_outlined, onChangePassword),
        ]),
      ]),
    );
  }
}

class ProfilePreferencesCard extends StatelessWidget {
  const ProfilePreferencesCard({super.key});

  @override
  Widget build(BuildContext context) => ListenableBuilder(
        listenable: AppLocaleController.instance,
        builder: (context, _) {
          final isArabic = AppLocaleController.instance.isArabic;
          Widget row(String title, Widget trailing) => Row(children: [
                trailing,
                const Spacer(),
                Text(title,
                    style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w700,
                        color: AppColors.ink)),
              ]);
          return Container(
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: AppColors.surface,
              borderRadius: BorderRadius.circular(18),
              border: Border.all(color: AppColors.cardBorder),
            ),
            child: Column(children: [
              row(isArabic ? 'المظهر (فاتح / داكن)' : 'Appearance (light / dark)',
                  const AppThemeSwitcherButton()),
              Divider(height: 18, color: AppColors.cardBorder),
              row(
                isArabic ? 'اللغة' : 'Language',
                InkWell(
                  borderRadius: BorderRadius.circular(20),
                  onTap: AppLocaleController.instance.toggle,
                  child: Container(
                    padding:
                        const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
                    decoration: BoxDecoration(
                      color: AppColors.surfaceLight,
                      borderRadius: BorderRadius.circular(20),
                      border: Border.all(color: AppColors.cardBorder),
                    ),
                    child: Row(mainAxisSize: MainAxisSize.min, children: [
                      MotionIcon(Icons.language, color: AppColors.ink, size: 15),
                      const SizedBox(width: 5),
                      Text(isArabic ? 'English' : 'العربية',
                          style: TextStyle(
                              fontSize: 11,
                              fontWeight: FontWeight.bold,
                              color: AppColors.ink)),
                    ]),
                  ),
                ),
              ),
            ]),
          );
        },
      );
}

class ProfileSecurityRow extends StatelessWidget {
  final IconData icon;
  final String title;
  final String subtitle;
  final String status;
  const ProfileSecurityRow({
    super.key,
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.status,
  });

  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.all(9),
        decoration: BoxDecoration(
            color: AppColors.surfaceLight, borderRadius: BorderRadius.circular(11)),
        child: Row(children: [
          ProfileTag(text: status),
          const Spacer(),
          Flexible(
            flex: 4,
            child: Column(crossAxisAlignment: CrossAxisAlignment.end, children: [
              Text(title,
                  textAlign: TextAlign.right,
                  style: TextStyle(
                      fontSize: 9, fontWeight: FontWeight.w600, color: AppColors.ink)),
              Text(subtitle,
                  textAlign: TextAlign.right,
                  style: TextStyle(fontSize: 8, color: AppColors.textSecondary)),
            ]),
          ),
          const SizedBox(width: 8),
          CircleAvatar(
              radius: 15,
              backgroundColor: AppColors.cardBorder,
              child: MotionIcon(icon, size: 16, color: AppColors.ink)),
        ]),
      );
}

/// A row from `recentAuditLogs`.
class ProfileAuditEntryTile extends StatelessWidget {
  final BossAuditLog log;
  const ProfileAuditEntryTile({super.key, required this.log});

  Color get _color => switch (log.status.kind) {
        BossStatusKind.rejected || BossStatusKind.failed => AppColors.dangerDark,
        BossStatusKind.approved ||
        BossStatusKind.resolved ||
        BossStatusKind.succeeded =>
          AppColors.infoDark,
        _ => AppColors.textSecondary,
      };

  IconData get _icon => switch (log.status.kind) {
        BossStatusKind.rejected || BossStatusKind.failed => Icons.cancel_outlined,
        BossStatusKind.approved ||
        BossStatusKind.resolved ||
        BossStatusKind.succeeded =>
          Icons.gavel_outlined,
        _ => Icons.policy_outlined,
      };

  @override
  Widget build(BuildContext context) {
    final color = _color;
    return Container(
      padding: const EdgeInsets.all(9),
      decoration: BoxDecoration(
          color: AppColors.surfaceLight, borderRadius: BorderRadius.circular(11)),
      child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
        CircleAvatar(
            radius: 14,
            backgroundColor: color.withValues(alpha: .12),
            child: MotionIcon(_icon, size: 16, color: color)),
        const SizedBox(width: 8),
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.end, children: [
            Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
              Text(bossShortTime(context, log.reviewedAt),
                  style: TextStyle(fontSize: 8, color: AppColors.textSecondary)),
              Flexible(
                child: Text(log.title,
                    textAlign: TextAlign.right,
                    style: TextStyle(
                        fontSize: 9,
                        fontWeight: FontWeight.bold,
                        color: AppColors.ink)),
              ),
            ]),
            if (log.note.isNotEmpty) ...[
              const SizedBox(height: 4),
              Text(log.note,
                  textAlign: TextAlign.right,
                  style: TextStyle(
                      fontSize: 8, height: 1.4, color: AppColors.textSecondary)),
            ],
            const SizedBox(height: 4),
            Row(mainAxisAlignment: MainAxisAlignment.end, children: [
              if (log.status.raw.isNotEmpty)
                Text(log.status.raw,
                    style: TextStyle(fontSize: 8, color: AppColors.infoDark)),
              const SizedBox(width: 9),
              if (log.code.isNotEmpty) ProfileTag(text: '#${log.code}'),
            ]),
          ]),
        ),
      ]),
    );
  }
}
