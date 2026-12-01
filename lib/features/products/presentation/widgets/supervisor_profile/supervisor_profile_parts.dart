import 'package:flutter/material.dart';
import 'package:barwah_app/core/auth/auth_session.dart';
import 'package:barwah_app/core/theme/app_colors.dart';
import 'package:barwah_app/features/services_supervisor/presentation/screens/services_supervisor_wallet_screen.dart';
import 'package:barwah_app/features/services_supervisor/presentation/widgets/services_wallet/services_wallet_parts.dart';
import 'package:barwah_app/l10n/app_localizations.dart';
import 'package:barwah_app/core/widgets/motion_icon.dart';

class SupervisorProfileWalletCard extends StatelessWidget {
  const SupervisorProfileWalletCard({super.key, 
    required this.l10n,
    required this.openPage,
    required this.auditActionKeyPrefix,
  });

  final AppLocalizations l10n;
  final void Function(Widget) openPage;
  final String auditActionKeyPrefix;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: AppColors.surface,
      borderRadius: BorderRadius.circular(16),
      child: InkWell(
        borderRadius: BorderRadius.circular(16),
        onTap: () => openPage(
          ServicesSupervisorWalletScreen(
            owner: auditActionKeyPrefix.startsWith('wasalny_')
                ? SupervisorWalletOwner.wasalny
                : SupervisorWalletOwner.product,
          ),
        ),
        child: Container(
          padding: const EdgeInsets.all(15),
          decoration: supervisorProfileCardDecoration(),
          child: Row(
            children: [
              Container(
                width: 42,
                height: 42,
                decoration: BoxDecoration(
                  color: AppColors.infoLight,
                  borderRadius: BorderRadius.circular(13),
                ),
                child: MotionIcon(
                  Icons.account_balance_wallet_outlined,
                  color: AppColors.info,
                ),
              ),
              const SizedBox(width: 11),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      l10n.productProfileWalletBalance,
                      style: TextStyle(
                        color: AppColors.textSecondary,
                        fontSize: 10,
                      ),
                    ),
                    const SizedBox(height: 3),
                    Text(
                      supervisorProfileRemote ? 'عرض المحفظة' : l10n.productProfileWalletAmount,
                      style: TextStyle(
                        color: AppColors.ink,
                        fontSize: 19,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    const SizedBox(height: 3),
                    Text(
                      supervisorProfileRemote ? '' : l10n.productProfileWalletDetail,
                      maxLines: 1,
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
              MotionIcon(Icons.arrow_forward_ios,
                  size: 15, color: AppColors.textSecondary),
            ],
          ),
        ),
      ),
    );
  }
}

class SupervisorProfileSecurityCard extends StatelessWidget {
  const SupervisorProfileSecurityCard({super.key, 
    required this.l10n,
    required this.changePassword,
    required this.passwordChangedText,
  });

  final AppLocalizations l10n;
  final Future<void> Function() changePassword;
  final String? passwordChangedText;

  @override
  Widget build(BuildContext context) {
    final ar = l10n.localeName.startsWith('ar');
    return Material(
      color: AppColors.surface,
      borderRadius: BorderRadius.circular(16),
      child: InkWell(
        borderRadius: BorderRadius.circular(16),
        onTap: changePassword,
        child: Container(
          padding: const EdgeInsets.all(15),
          decoration: supervisorProfileCardDecoration(),
          child: Row(
            children: [
              Container(
                width: 42,
                height: 42,
                decoration: BoxDecoration(
                  color: AppColors.infoLight,
                  borderRadius: BorderRadius.circular(13),
                ),
                child: MotionIcon(Icons.lock_reset, color: AppColors.info),
              ),
              const SizedBox(width: 11),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      ar ? 'تغيير كلمة المرور' : 'Change password',
                      style: TextStyle(
                        color: AppColors.ink,
                        fontSize: 13,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    if (passwordChangedText != null) ...[
                      const SizedBox(height: 3),
                      Text(
                        passwordChangedText!,
                        style: TextStyle(
                            color: AppColors.textSecondary, fontSize: 10),
                      ),
                    ],
                  ],
                ),
              ),
              MotionIcon(Icons.arrow_forward_ios,
                  size: 15, color: AppColors.textSecondary),
            ],
          ),
        ),
      ),
    );
  }
}

class SupervisorProfileDocuments extends StatelessWidget {
  const SupervisorProfileDocuments({super.key, 
    required this.l10n,
    required this.showMyAccess,
    required this.showInformation,
  });

  final AppLocalizations l10n;
  final Future<void> Function(AppLocalizations) showMyAccess;
  final Future<void> Function(String, String, AppLocalizations) showInformation;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(8),
      decoration: supervisorProfileCardDecoration(),
      child: Column(
        children: [
          supervisorProfileDocumentTile(
            l10n,
            title: l10n.productProfileAuthorization,
            subtitle: l10n.productProfileAuthorizationSubtitle,
            badge: l10n.productProfileActive,
            icon: Icons.badge_outlined,
            onTap: () => AuthSession.isSignedIn
                ? showMyAccess(l10n)
                : showInformation(
                    l10n.productProfileAuthorization,
                    l10n.productProfileAuthorizationSubtitle,
                    l10n,
                  ),
          ),
          const SizedBox(height: 7),
          supervisorProfileDocumentTile(
            l10n,
            title: l10n.productProfilePolicy,
            subtitle: l10n.productProfilePolicySubtitle,
            badge: '2025',
            icon: Icons.menu_book_outlined,
            onTap: () => showInformation(
              l10n.productProfilePolicy,
              l10n.productProfilePolicySubtitle,
              l10n,
            ),
          ),
          const SizedBox(height: 7),
          supervisorProfileDocumentTile(
            l10n,
            title: l10n.productProfileDelegation,
            subtitle: l10n.productProfileDelegationSubtitle,
            badge: l10n.productProfileReview,
            icon: Icons.gavel_outlined,
            onTap: () => showInformation(
              l10n.productProfileDelegation,
              l10n.productProfileDelegationSubtitle,
              l10n,
            ),
          ),
        ],
      ),
    );
  }
}

bool get supervisorProfileRemote => AuthSession.isSignedIn;

Widget supervisorProfileDocumentTile(
  AppLocalizations l10n, {
  required String title,
  required String subtitle,
  required String badge,
  required IconData icon,
  required VoidCallback onTap,
}) {
  return Material(
    color: AppColors.surfaceLight,
    borderRadius: BorderRadius.circular(12),
    child: InkWell(
      borderRadius: BorderRadius.circular(12),
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 9),
        child: Row(
          children: [
            Container(
              width: 34,
              height: 34,
              decoration: BoxDecoration(
                color: AppColors.surface,
                borderRadius: BorderRadius.circular(10),
              ),
              child: MotionIcon(icon, color: AppColors.ink, size: 18),
            ),
            const SizedBox(width: 9),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      color: AppColors.ink,
                      fontSize: 10,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  const SizedBox(height: 3),
                  Text(
                    subtitle,
                    maxLines: 1,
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
            supervisorProfileSmallBadge(badge),
          ],
        ),
      ),
    ),
  );
}

Widget supervisorProfileSectionHeading(
  String title,
  IconData icon, {
  String? trailing,
}) {
  return Row(
    children: [
      MotionIcon(icon, size: 17, color: AppColors.info),
      const SizedBox(width: 6),
      Expanded(
        child: Text(
          title,
          style: TextStyle(
            color: AppColors.ink,
            fontSize: 15,
            fontWeight: FontWeight.w800,
          ),
        ),
      ),
      if (trailing != null)
        Text(
          trailing,
          style: TextStyle(
            color: AppColors.textSecondary,
            fontSize: 8,
          ),
        ),
    ],
  );
}

Widget supervisorProfileSmallBadge(String label) {
  return Container(
    padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 4),
    decoration: BoxDecoration(
      color: AppColors.surface,
      borderRadius: BorderRadius.circular(10),
    ),
    child: Text(
      label,
      style: TextStyle(
        color: AppColors.info,
        fontSize: 8,
        fontWeight: FontWeight.w700,
      ),
    ),
  );
}

BoxDecoration supervisorProfileCardDecoration() => BoxDecoration(
      color: AppColors.surface,
      borderRadius: BorderRadius.circular(16),
      border: Border.all(color: AppColors.cardBorder),
      boxShadow: [
        BoxShadow(
          color: Colors.black.withValues(alpha: .02),
          blurRadius: 8,
          offset: const Offset(0, 2),
        ),
      ],
    );
