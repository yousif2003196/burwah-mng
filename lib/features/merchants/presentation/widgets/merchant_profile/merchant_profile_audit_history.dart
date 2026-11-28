import 'package:flutter/material.dart';
import 'package:intl/intl.dart' as intl;
import 'package:barwah_app/core/theme/app_colors.dart';
import 'package:barwah_app/features/merchants/domain/entities/merchant_supervisor_audit_event.dart';
import 'package:barwah_app/l10n/app_localizations.dart';
import 'package:barwah_app/core/widgets/motion_icon.dart';
import 'package:barwah_app/features/merchants/presentation/widgets/merchant_profile/merchant_profile_parts.dart';

class MerchantProfileAuditHistory extends StatelessWidget {
  const MerchantProfileAuditHistory({super.key, 
    required this.l10n,
    required this.auditEvents,
    required this.auditError,
    required this.data,
    required this.showAllAuditEvents,
  });

  final AppLocalizations l10n;
  final List<MerchantSupervisorAuditEvent> auditEvents;
  final Object? auditError;
  final MerchantProfileMerchantProfileData data;
  final Future<void> Function(AppLocalizations) showAllAuditEvents;

  @override
  Widget build(BuildContext context) {
    final latestEvent = auditEvents.isEmpty ? null : auditEvents.first;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(15),
        border: Border.all(color: AppColors.cardBorder),
      ),
      child: Column(
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  l10n.merchantProfileLatestActivities,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    color: AppColors.ink,
                    fontSize: 11,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
            ],
          ),
          if (auditError != null)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 10),
              child: Text(
                l10n.merchantAuditLoadError,
                style: TextStyle(
                  color: AppColors.danger,
                  fontSize: 12,
                ),
              ),
            ),
          if (data.activities.isEmpty && latestEvent == null)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 14),
              child: Text(
                l10n.merchantProfileNoLocalActivity,
                style: TextStyle(
                  color: AppColors.textSecondary,
                  fontSize: 12,
                ),
              ),
            ),
          if (latestEvent != null) ...[
            Divider(height: 1, color: AppColors.surfaceHighlight),
            InkWell(
              borderRadius: BorderRadius.circular(10),
              onTap: () => showAllAuditEvents(l10n),
              child: Padding(
                padding: const EdgeInsets.symmetric(vertical: 4),
                child: merchantProfileActivity(
                  icon: Icons.fact_check_outlined,
                  title: latestEvent.action,
                  subtitle: [
                    latestEvent.subject,
                    if (latestEvent.details.isNotEmpty) latestEvent.details,
                  ].join(' · '),
                  time: intl.DateFormat.yMd(l10n.localeName)
                      .add_jm()
                      .format(latestEvent.occurredAt),
                ),
              ),
            ),
            Align(
              alignment: AlignmentDirectional.centerStart,
              child: TextButton.icon(
                onPressed: () => showAllAuditEvents(l10n),
                icon: const MotionIcon(Icons.history, size: 16),
                label: Text(l10n.localeName.startsWith('ar')
                    ? 'عرض كل الحركات'
                    : 'View all activity'),
              ),
            ),
          ],
          if (data.activities.isNotEmpty) ...[
            Divider(height: 1, color: AppColors.surfaceHighlight),
            merchantProfileActivity(
              icon: Icons.settings_outlined,
              title: l10n.merchantProfilePreferenceUpdated,
              subtitle:
                  '${data.activities.first.setting == 'fieldAvailability' ? l10n.merchantProfileAvailability : l10n.merchantProfileDirectNotifications} · ${data.activities.first.enabled ? l10n.merchantProfileEnabled : l10n.merchantProfileDisabled}',
              time: intl.DateFormat.yMd(l10n.localeName)
                  .add_jm()
                  .format(data.activities.first.occurredAt),
            ),
          ],
        ],
      ),
    );
  }
}
