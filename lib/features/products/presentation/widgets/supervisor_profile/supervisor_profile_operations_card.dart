import 'package:flutter/material.dart';
import 'package:barwah_app/core/theme/app_colors.dart';
import 'package:barwah_app/features/products/presentation/screens/product_reports_screen.dart';
import 'package:barwah_app/features/products/presentation/screens/product_supervisor_audit_screen.dart';
import 'package:barwah_app/features/products/presentation/screens/product_supervisor_chats_screen.dart';
import 'package:barwah_app/features/products/presentation/screens/product_supervisor_support_screen.dart';
import 'package:barwah_app/l10n/app_localizations.dart';
import 'package:barwah_app/core/widgets/motion_icon.dart';
import 'package:barwah_app/features/products/presentation/widgets/supervisor_profile/supervisor_profile_parts.dart';

class SupervisorProfileOperationsCard extends StatelessWidget {
  const SupervisorProfileOperationsCard({super.key, 
    required this.l10n,
    required this.urgentNotifications,
    required this.preferencesLoaded,
    required this.preferencesLoadError,
    required this.isSavingPreference,
    required this.updateAuditedPreference,
    required this.setUrgentNotifications,
    required this.openPage,
    required this.auditActionKeyPrefix,
    required this.isWasalny,
    required this.showGenericComplaintsShortcut,
    required this.conversationsAccountId,
    required this.additionalOperations,
  });

  final AppLocalizations l10n;
  final bool urgentNotifications;
  final bool preferencesLoaded;
  final Object? preferencesLoadError;
  final bool isSavingPreference;
  final Future<void> Function({required bool value, required String actionKey, required String subject, required String details, required String preferenceKey, required ValueChanged<bool> updateValue}) updateAuditedPreference;
  final void Function(bool) setUrgentNotifications;
  final void Function(Widget) openPage;
  final String auditActionKeyPrefix;
  final bool isWasalny;
  final bool showGenericComplaintsShortcut;
  final String conversationsAccountId;
  final List<Widget> additionalOperations;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 5),
      decoration: supervisorProfileCardDecoration(),
      child: Column(
        children: [
          supervisorProfileOperationToggle(
            icon: Icons.notifications_active_outlined,
            iconColor: AppColors.danger,
            title: l10n.productProfileUrgentAlerts,
            subtitle: l10n.productProfileUrgentAlertsSubtitle,
            value: urgentNotifications,
            toggleKey: const ValueKey(
              'product_profile_urgent_notifications_toggle',
            ),
            onChanged: preferencesLoaded &&
                    preferencesLoadError == null &&
                    !isSavingPreference
                ? (value) => updateAuditedPreference(
                      value: value,
                      actionKey: 'profile_urgent_notifications_changed',
                      subject: l10n.productProfileUrgentAlerts,
                      details: value
                          ? l10n.productAuditEnabled
                          : l10n.productAuditDisabled,
                      preferenceKey: 'urgentNotifications',
                      updateValue: setUrgentNotifications,
                    )
                : null,
          ),
          supervisorProfileOperationLink(
            icon: Icons.history,
            title: l10n.productAuditHistoryTitle,
            subtitle: l10n.productAuditHistorySubtitle,
            onTap: () => openPage(
              ProductSupervisorAuditScreen(
                actionKeyPrefix: auditActionKeyPrefix.isEmpty
                    ? null
                    : (supervisorProfileRemote && isWasalny ? 'used_' : auditActionKeyPrefix),
              ),
            ),
          ),
          // Products supervisor: complaints, escalations and auction reports
          // became the "complaints" tab, and the reports moved here in their
          // place.
          if (showGenericComplaintsShortcut)
            supervisorProfileOperationLink(
              icon: Icons.bar_chart_outlined,
              title: 'التقارير',
              subtitle: 'أداؤك وأداء القسم حسب الفترة وتصدير البيانات',
              onTap: () => openPage(Scaffold(
                backgroundColor: AppColors.scaffold,
                appBar: AppBar(
                  backgroundColor: AppColors.surface,
                  foregroundColor: AppColors.ink,
                  title: const Text('التقارير'),
                ),
                body: const ProductReportsScreen(),
              )),
            ),
          supervisorProfileOperationLink(
            icon: Icons.chat_outlined,
            title: 'التواصل مع المشرفين والدعم',
            subtitle: 'المشرف المالي والمدير التنفيذي وفريق الدعم التقني',
            onTap: () => openPage(ProductSupervisorChatsScreen(
              accountId: conversationsAccountId,
            )),
          ),
          supervisorProfileOperationLink(
            icon: Icons.support_agent,
            title: l10n.productSupportTitle,
            subtitle: l10n.productSupportSubtitle,
            onTap: () => openPage(const ProductSupervisorSupportScreen()),
          ),
          ...additionalOperations,
        ],
      ),
    );
  }
}

Widget supervisorProfileOperationToggle({
  required IconData icon,
  required Color iconColor,
  required String title,
  required String subtitle,
  required bool value,
  required ValueChanged<bool>? onChanged,
  required Key toggleKey,
}) {
  return Padding(
    padding: const EdgeInsets.symmetric(vertical: 5),
    child: Row(
      children: [
        supervisorProfileOperationIcon(icon, iconColor),
        const SizedBox(width: 9),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                title,
                style: TextStyle(
                  color: AppColors.ink,
                  fontSize: 11,
                  fontWeight: FontWeight.w700,
                ),
              ),
              const SizedBox(height: 2),
              Text(
                subtitle,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  color: AppColors.textSecondary,
                  fontSize: 8,
                ),
              ),
            ],
          ),
        ),
        const SizedBox(width: 6),
        Switch.adaptive(
          key: toggleKey,
          value: value,
          onChanged: onChanged,
          activeTrackColor: AppColors.success,
        ),
      ],
    ),
  );
}

Widget supervisorProfileOperationLink({
  required IconData icon,
  required String title,
  required String subtitle,
  required VoidCallback onTap,
}) {
  return Material(
    color: Colors.transparent,
    child: InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(10),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 9),
        child: Row(
          children: [
            supervisorProfileOperationIcon(icon, AppColors.info),
            const SizedBox(width: 9),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    style: TextStyle(
                      color: AppColors.ink,
                      fontSize: 11,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    subtitle,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      color: AppColors.textSecondary,
                      fontSize: 8,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 8),
            MotionIcon(Icons.chevron_right,
                size: 20, color: AppColors.textSecondary),
          ],
        ),
      ),
    ),
  );
}

Widget supervisorProfileOperationIcon(IconData icon, Color color) {
  return Container(
    width: 35,
    height: 35,
    decoration: BoxDecoration(
      color: color.withValues(alpha: .12),
      shape: BoxShape.circle,
    ),
    child: MotionIcon(icon, color: color, size: 18),
  );
}
