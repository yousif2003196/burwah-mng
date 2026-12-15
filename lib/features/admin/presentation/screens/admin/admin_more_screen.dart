import 'package:flutter/material.dart';

import 'package:barwah_app/core/localization/app_locale_controller.dart';
import 'package:barwah_app/core/theme/app_theme_switcher.dart';
import 'package:barwah_app/core/theme/app_colors.dart';
import 'package:barwah_app/features/admin/presentation/screens/admin/admin_account_settings_screen.dart';
import 'package:barwah_app/features/admin/presentation/screens/admin/admin_audit_screen.dart';
import 'package:barwah_app/features/admin/presentation/screens/admin/admin_service_commission_screen.dart';
import 'package:barwah_app/features/admin/presentation/screens/admin/admin_social_links_screen.dart';
import 'package:barwah_app/features/admin/presentation/screens/admin/admin_subscriptions_screen.dart';
import 'package:barwah_app/features/admin/presentation/screens/puse/puse_backup_screen.dart';
import 'package:barwah_app/features/admin/presentation/screens/puse/puse_cms_screen.dart';
import 'package:barwah_app/features/admin/presentation/screens/puse/puse_control_screen.dart';
import 'package:barwah_app/features/admin/presentation/utils/admin_text.dart';
import 'package:barwah_app/features/admin/presentation/widgets/admin_subpage.dart';
import 'package:barwah_app/features/admin/presentation/widgets/admin_widgets.dart';
import 'package:barwah_app/features/admin/presentation/widgets/admin_controls.dart';
import 'package:barwah_app/core/widgets/motion_icon.dart';

/// More: profile, app control (both apps), terms, rates, subscriptions,
/// account and security, audit log, backup, language, theme, sign out.
class AdminMoreScreen extends StatelessWidget {
  final VoidCallback onLogout;

  const AdminMoreScreen({super.key, required this.onLogout});

  void _openAudit(BuildContext context) {
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (routeContext) => Scaffold(
          backgroundColor: AppColors.scaffold,
          appBar: AppBar(
            backgroundColor: AppColors.surface,
            foregroundColor: AppColors.ink,
            elevation: 0.5,
            title: Text(
              adminText(routeContext,
                  ar: 'سجل التدقيق والإعدادات', en: 'Audit log & settings'),
              style: const TextStyle(fontSize: 15, fontWeight: FontWeight.bold),
            ),
          ),
          body: const AdminAuditScreen(),
        ),
      ),
    );
  }

  void _push(BuildContext context, Widget page) {
    Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => page));
  }

  @override
  Widget build(BuildContext context) {
    final isArabic = adminIsArabic(context);
    return AdminPage(
      children: [
        AdminCard(
          child: Row(
            children: [
              CircleAvatar(
                radius: 28,
                backgroundColor: AppColors.primaryDark,
                child: MotionIcon(Icons.person_outline, color: Colors.white, size: 28),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      adminText(context, ar: 'الأدمن العام', en: 'General Admin'),
                      style: TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.bold,
                          color: AppColors.ink),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      'admin@barwah.com',
                      textDirection: TextDirection.ltr,
                      style: TextStyle(
                          fontSize: 11.5, color: AppColors.textSecondary),
                    ),
                    const SizedBox(height: 6),
                    Row(
                      children: [
                        const AdminChip(label: '#ADM-01', tone: AdminTone.neutral),
                        const SizedBox(width: 6),
                        AdminChip(
                            label: adminText(context,
                                ar: 'صلاحيات Root', en: 'Root access'),
                            tone: AdminTone.success),
                      ],
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
        AdminSectionTitle(
          icon: Icons.toggle_on_outlined,
          title: adminText(context, ar: 'التطبيقات', en: 'Apps'),
        ),
        AdminListRow(
          icon: Icons.power_settings_new_rounded,
          color: AppColors.danger,
          title: adminText(context,
              ar: 'التحكم في التطبيقات', en: 'App control'),
          subtitle: adminText(context,
              ar: 'تشغيل / إيقاف مؤقت / جزئي / كلي لتطبيق المستخدم وتطبيق الإدارة، والتحديث الإجباري ومفاتيح الدفع',
              en: 'Run / pause / partial / full stop for both apps, force update and payment switches'),
          onTap: () => pushAdminSubPage(context,
              (ar: 'التحكم في التطبيقات', en: 'App control'),
              const PuseControlScreen()),
        ),
        const SizedBox(height: 8),
        AdminListRow(
          icon: Icons.gavel_outlined,
          color: AppColors.purple,
          title: adminText(context, ar: 'الشروط والسياسات', en: 'Terms & policies'),
          subtitle: adminText(context,
              ar: 'تعديل شروط الاستخدام والخصوصية فورياً',
              en: 'Edit terms of use and privacy instantly'),
          onTap: () => _push(context, const PuseCmsScreen()),
        ),
        const SizedBox(height: 8),
        AdminListRow(
          icon: Icons.share_outlined,
          color: AppColors.success,
          title: adminText(context, ar: 'لينكات التواصل', en: 'Social links'),
          subtitle: adminText(context,
              ar: 'واتساب وفيسبوك وتيك توك اللي بتظهر في تطبيق اليوزر',
              en: 'WhatsApp, Facebook and TikTok shown in the user app'),
          onTap: () => _push(context, const AdminSocialLinksScreen()),
        ),
        AdminSectionTitle(
          icon: Icons.percent_rounded,
          title: adminText(context, ar: 'النسب', en: 'Rates'),
        ),
        AdminListRow(
          icon: Icons.percent_rounded,
          color: AppColors.successDark,
          title: adminText(context, ar: 'نسبة التطبيق من الخدمات', en: 'App share of services'),
          subtitle: adminText(context,
              ar: 'نسبة عامة ونسبة لكل قسم، والمقدم بيشوف السعر بعد خصمها',
              en: 'General and per-section percent; providers see the price after it'),
          onTap: () => _push(context, const AdminServiceCommissionScreen()),
        ),
        AdminSectionTitle(
          icon: Icons.settings_outlined,
          title: adminText(context, ar: 'النظام وحسابي', en: 'System & account'),
        ),
        AdminListRow(
          icon: Icons.event_repeat_outlined,
          color: AppColors.danger,
          title: adminText(context,
              ar: 'اشتراكات المنظومة', en: 'System subscriptions'),
          subtitle: adminText(context,
              ar: 'تذكيرات تجديد APIs والمتاجر والخرائط والسيرفرات',
              en: 'Renewals for APIs, stores, maps and servers'),
          onTap: () => _push(context, const AdminSubscriptionsScreen()),
        ),
        const SizedBox(height: 8),
        AdminListRow(
          icon: Icons.manage_accounts_outlined,
          color: AppColors.purple,
          title: adminText(context,
              ar: 'إعدادات الحساب والدفع', en: 'Account & payment settings'),
          subtitle: adminText(context,
              ar: 'الحساب، الأمان، وربط بوابات الدفع',
              en: 'Account, security and payment gateways'),
          onTap: () => _push(context, const AdminAccountSettingsScreen()),
        ),
        const SizedBox(height: 8),
        AdminListRow(
          icon: Icons.history_edu_outlined,
          color: AppColors.info,
          title: adminText(context,
              ar: 'سجل التدقيق والإعدادات', en: 'Audit log & settings'),
          subtitle: adminText(context,
              ar: 'كل القرارات والتغييرات على الحسابات',
              en: 'Every decision and account change'),
          onTap: () => _openAudit(context),
        ),
        const SizedBox(height: 8),
        AdminListRow(
          icon: Icons.security_outlined,
          color: AppColors.danger,
          title: adminText(context,
              ar: 'النسخ الاحتياطي والأمان', en: 'Backup & security'),
          subtitle: adminText(context,
              ar: 'النسخ الاحتياطية ومحاولات الدخول غير المصرح بها',
              en: 'Backups and unauthorized login attempts'),
          onTap: () => _push(context, const PuseBackupScreen()),
        ),
        const SizedBox(height: 8),
        AdminListRow(
          icon: Icons.language,
          color: AppColors.purple,
          title: adminText(context, ar: 'لغة التطبيق', en: 'App language'),
          subtitle: isArabic ? 'العربية' : 'English',
          trailing: AdminChip(
            label: isArabic ? 'English' : 'العربية',
            tone: AdminTone.info,
          ),
          onTap: AppLocaleController.instance.toggle,
        ),
        const SizedBox(height: 8),
        AdminListRow(
          icon: Icons.brightness_6_outlined,
          color: AppColors.info,
          title: adminText(context, ar: 'المظهر', en: 'Appearance'),
          subtitle: adminText(context,
              ar: 'فاتح / داكن / حسب الجهاز', en: 'Light / Dark / System'),
          trailing: const AppThemeSwitcherButton(dense: true),
          onTap: () => showAppThemeSheet(context),
        ),
        const SizedBox(height: 18),
        SizedBox(
          height: 50,
          child: OutlinedButton.icon(
            onPressed: onLogout,
            style: OutlinedButton.styleFrom(
              foregroundColor: AppColors.dangerDark,
              side: BorderSide(color: AppColors.dangerBorder),
              backgroundColor: AppColors.dangerLight,
              shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(14)),
            ),
            icon: const MotionIcon(Icons.logout_rounded),
            label: Text(
              adminText(context, ar: 'تسجيل الخروج', en: 'Log out'),
              style: const TextStyle(fontWeight: FontWeight.bold),
            ),
          ),
        ),
      ],
    );
  }
}
