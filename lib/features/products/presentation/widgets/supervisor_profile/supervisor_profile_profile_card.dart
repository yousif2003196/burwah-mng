import 'package:flutter/material.dart';
import 'package:barwah_app/core/auth/auth_session.dart';
import 'package:barwah_app/core/theme/app_colors.dart';
import 'package:barwah_app/l10n/app_localizations.dart';
import 'package:barwah_app/core/widgets/motion_icon.dart';
import 'package:barwah_app/features/products/presentation/widgets/supervisor_profile/supervisor_profile_parts.dart';

class SupervisorProfileProfileCard extends StatelessWidget {
  const SupervisorProfileProfileCard({super.key, 
    required this.l10n,
    required this.fieldAvailability,
    required this.preferencesLoaded,
    required this.preferencesLoadError,
    required this.isSavingPreference,
    required this.updateAuditedPreference,
    required this.setFieldAvailability,
  });

  final AppLocalizations l10n;
  final bool fieldAvailability;
  final bool preferencesLoaded;
  final Object? preferencesLoadError;
  final bool isSavingPreference;
  final Future<void> Function({required bool value, required String actionKey, required String subject, required String details, required String preferenceKey, required ValueChanged<bool> updateValue}) updateAuditedPreference;
  final void Function(bool) setFieldAvailability;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(15),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: AppColors.cardBorder),
      ),
      child: Column(
        children: [
          Row(
            children: [
              Stack(
                clipBehavior: Clip.none,
                children: [
                  Container(
                    width: 64,
                    height: 64,
                    decoration: BoxDecoration(
                      color: AppColors.surfaceHighlight,
                      borderRadius: BorderRadius.circular(15),
                      border: Border.all(color: AppColors.cardBorder),
                    ),
                    child: MotionIcon(
                      Icons.person,
                      size: 38,
                      color: AppColors.ink,
                    ),
                  ),
                  Positioned(
                    bottom: -4,
                    left: -4,
                    child: Container(
                      padding: const EdgeInsets.all(4),
                      decoration: BoxDecoration(
                        gradient: AppColors.blueFill,
                        boxShadow: AppColors.blueGlow,
                        color: AppColors.primaryDark,
                        shape: BoxShape.circle,
                        border: Border.fromBorderSide(
                          BorderSide(color: Colors.white, width: 2),
                        ),
                      ),
                      child: const MotionIcon(
                        Icons.verified,
                        size: 13,
                        color: Colors.white,
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      supervisorProfileRemote && AuthSession.name.isNotEmpty
                          ? AuthSession.name
                          : l10n.productProfileName,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        color: AppColors.ink,
                        fontSize: 16,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Row(
                      children: [
                        MotionIcon(Icons.location_on_outlined,
                            size: 14, color: AppColors.textSecondary),
                        const SizedBox(width: 3),
                        Expanded(
                          child: Text(
                            supervisorProfileRemote ? AuthSession.email : l10n.productProfileRegion,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              color: AppColors.textSecondary,
                              fontSize: 10,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 13),
          Wrap(
            spacing: 6,
            runSpacing: 6,
            alignment: WrapAlignment.spaceBetween,
            children: [
              supervisorProfileProfileBadge(
                supervisorProfileRemote ? supervisorProfileRoleLabel : l10n.productProfileSupervisorId,
                Icons.shield_outlined,
              ),
              supervisorProfileProfileBadge(
                l10n.productProfileVerified,
                Icons.verified_user_outlined,
              ),
            ],
          ),
          const SizedBox(height: 12),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 9),
            decoration: BoxDecoration(
              color: AppColors.surfaceLight,
              borderRadius: BorderRadius.circular(12),
            ),
            child: Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        l10n.productProfileFieldAvailability,
                        style: TextStyle(
                          color: AppColors.ink,
                          fontSize: 10,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      const SizedBox(height: 3),
                      Text(
                        l10n.productProfileFieldAvailabilityHint,
                        style: TextStyle(
                          color: AppColors.textSecondary,
                          fontSize: 9,
                        ),
                      ),
                    ],
                  ),
                ),
                Switch.adaptive(
                  key: const ValueKey(
                    'product_profile_field_availability_toggle',
                  ),
                  value: fieldAvailability,
                  onChanged: preferencesLoaded &&
                          preferencesLoadError == null &&
                          !isSavingPreference
                      ? (value) => updateAuditedPreference(
                            value: value,
                            actionKey: 'profile_field_availability_changed',
                            subject: l10n.productProfileFieldAvailability,
                            details: value
                                ? l10n.productAuditEnabled
                                : l10n.productAuditDisabled,
                            preferenceKey: 'fieldAvailability',
                            updateValue: setFieldAvailability,
                          )
                      : null,
                  activeTrackColor: AppColors.success,
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

String get supervisorProfileRoleLabel => switch (AuthSession.backendRole) {
      'SupervisorUsed' => 'مشرف وصلني (المستعمل)',
      'Admin' => 'مدير النظام',
      'BossOfSupervisor' => 'المدير التنفيذي',
      _ => 'مشرف مراجعة المنتجات الجديدة',
    };

Widget supervisorProfileProfileBadge(String label, IconData icon) {
  return Container(
    padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 5),
    decoration: BoxDecoration(
      color: AppColors.surfaceLight,
      borderRadius: BorderRadius.circular(20),
    ),
    child: Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        MotionIcon(icon, size: 13, color: AppColors.info),
        const SizedBox(width: 4),
        Text(
          label,
          style: TextStyle(
            color: AppColors.ink,
            fontSize: 9,
            fontWeight: FontWeight.w700,
          ),
        ),
      ],
    ),
  );
}
