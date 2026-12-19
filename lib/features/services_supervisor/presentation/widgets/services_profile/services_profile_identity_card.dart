import 'package:flutter/material.dart';
import 'package:barwah_app/core/network/service_department.dart';
import 'package:barwah_app/core/theme/app_colors.dart';
import 'package:barwah_app/l10n/app_localizations.dart';
import 'package:barwah_app/core/widgets/motion_icon.dart';
import 'package:barwah_app/core/auth/auth_session.dart';
import 'package:barwah_app/features/services_supervisor/presentation/widgets/services_profile/services_profile_parts.dart';

class ServicesProfileIdentityCard extends StatelessWidget {
  const ServicesProfileIdentityCard({super.key, 
    required this.l10n,
    required this.setting,
    required this.remoteName,
    required this.savedName,
    required this.remoteRegion,
    required this.savedCoverage,
    required this.savedPhone,
    required this.available,
    required this.hostContext,
  });

  final AppLocalizations l10n;
  final String? Function(String) setting;
  final String? remoteName;
  final String? savedName;
  final String? remoteRegion;
  final String? savedCoverage;
  final String? savedPhone;
  final bool available;
  final BuildContext hostContext;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: servicesProfileCardDecoration(),
      child: Column(
        children: [
          Row(
            children: [
              Container(
                width: 58,
                height: 66,
                decoration: BoxDecoration(
                  color: AppColors.surfaceHighlight,
                  borderRadius: BorderRadius.circular(14),
                ),
                clipBehavior: Clip.antiAlias,
                child: setting('profileImageUrl') == null
                    ? MotionIcon(
                        Icons.person,
                        color: AppColors.ink,
                        size: 36,
                      )
                    : Image.network(
                        setting('profileImageUrl')!,
                        fit: BoxFit.cover,
                        errorBuilder: (hostContext, error, stack) =>
                            MotionIcon(Icons.person, color: AppColors.ink, size: 36),
                      ),
              ),
              const SizedBox(width: 11),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      AuthSession.isSignedIn
                          ? (remoteName ?? AuthSession.name)
                          : savedName?.isNotEmpty == true
                          ? savedName!
                          : (remoteName ?? l10n.servicesProfileName),
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        color: AppColors.ink,
                        fontSize: 16,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    const SizedBox(height: 4),
                    ServicesProfileInfoBadge(
                      icon: Icons.verified_user_outlined,
                      label: AuthSession.isSignedIn
                          ? (ServiceDepartment.isRides ? 'مشرف وصلني' : (setting('roleTitle') ?? 'مشرف الخدمات'))
                          : l10n.servicesProfileIdentity,
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Align(
            alignment: AlignmentDirectional.centerEnd,
            child: Text(
              AuthSession.isSignedIn
                  ? (remoteRegion ?? (isArabicName(l10n) ? 'المنطقة غير محددة' : 'No region set'))
                  : savedCoverage?.isNotEmpty == true
                  ? savedCoverage!
                  : (remoteRegion ?? l10n.servicesProfileCoverage),
              style: TextStyle(
                color: AppColors.textSecondary,
                fontSize: 10,
              ),
            ),
          ),
          if (AuthSession.isSignedIn && (setting('phone') != null || setting('email') != null)) ...[
            const SizedBox(height: 8),
            Align(
              alignment: AlignmentDirectional.centerEnd,
              child: Text(
                [setting('phone'), setting('email')].whereType<String>().join(' • '),
                style: TextStyle(
                  color: AppColors.textSecondary,
                  fontSize: 10,
                ),
              ),
            ),
          ] else if (savedPhone?.isNotEmpty == true) ...[
            const SizedBox(height: 8),
            Align(
              alignment: AlignmentDirectional.centerEnd,
              child: Text(
                savedPhone!,
                style: TextStyle(
                  color: AppColors.textSecondary,
                  fontSize: 10,
                ),
              ),
            ),
          ],
          const SizedBox(height: 10),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 10),
            decoration: BoxDecoration(
              color: AppColors.surfaceLight,
              borderRadius: BorderRadius.circular(11),
            ),
            child: Row(
              children: [
                MotionIcon(Icons.circle,
                    color: !AuthSession.isSignedIn || available ? AppColors.success : AppColors.textMuted, size: 10),
                const SizedBox(width: 7),
                Expanded(
                  child: Text(
                    !AuthSession.isSignedIn
                        ? l10n.servicesProfileAvailability
                        : available
                            ? 'متاح للعمل'
                            : 'غير متاح حالياً',
                    style: TextStyle(
                      color: AppColors.textPrimary,
                      fontSize: 10,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
                ServicesProfileInfoBadge(
                  icon: Icons.shield_outlined,
                  label: AuthSession.isSignedIn
                      ? (setting('code') == null ? '—' : '#${setting('code')}')
                      : l10n.servicesSupervisorBadgeCode,
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

bool isArabicName(AppLocalizations l10n) => l10n.localeName.startsWith('ar');

class ServicesProfileInfoBadge extends StatelessWidget {
  final IconData icon;
  final String label;

  const ServicesProfileInfoBadge({super.key, required this.icon, required this.label});

  @override
  Widget build(BuildContext context) {
    return Container(
      constraints: const BoxConstraints(maxWidth: 170),
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 5),
      decoration: BoxDecoration(
        color: AppColors.surfaceLight,
        borderRadius: BorderRadius.circular(18),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          MotionIcon(icon, color: AppColors.info, size: 12),
          const SizedBox(width: 4),
          Flexible(
            child: Text(
              label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                color: AppColors.ink,
                fontSize: 8,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
