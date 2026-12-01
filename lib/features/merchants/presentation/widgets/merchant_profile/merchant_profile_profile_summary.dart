import 'package:flutter/material.dart';
import 'package:barwah_app/core/widgets/motion.dart';
import 'package:barwah_app/core/theme/app_colors.dart';
import 'package:barwah_app/features/merchants/presentation/screens/supervised_merchants_screen.dart';
import 'package:barwah_app/l10n/app_localizations.dart';
import 'package:barwah_app/core/widgets/motion_icon.dart';
import 'package:barwah_app/features/merchants/presentation/widgets/merchant_profile/merchant_profile_parts.dart';

class MerchantProfileProfileSummary extends StatelessWidget {
  const MerchantProfileProfileSummary({super.key, 
    required this.l10n,
    required this.onSupervisedMerchantsTap,
  });

  final AppLocalizations l10n;
  final VoidCallback? onSupervisedMerchantsTap;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(16),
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
                    width: 62,
                    height: 62,
                    decoration: BoxDecoration(
                      color: AppColors.surfaceHighlight,
                      borderRadius: BorderRadius.circular(14),
                      border: Border.all(color: AppColors.cardBorder),
                    ),
                    child: MotionIcon(
                      Icons.person,
                      size: 38,
                      color: AppColors.ink,
                    ),
                  ),
                  Positioned(
                    bottom: -5,
                    left: -5,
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
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    Text(
                      l10n.merchantProfileName,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      textAlign: TextAlign.end,
                      style: TextStyle(
                        color: AppColors.ink,
                        fontWeight: FontWeight.bold,
                        fontSize: 17,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      l10n.merchantProfileRegion,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      textAlign: TextAlign.end,
                      style: TextStyle(
                        color: AppColors.textSecondary,
                        fontSize: 11,
                      ),
                    ),
                    const SizedBox(height: 7),
                    Wrap(
                      alignment: WrapAlignment.end,
                      spacing: 6,
                      runSpacing: 5,
                      children: [
                        merchantProfilePill(
                          l10n.merchantProfileSupervisorId,
                          AppColors.surfaceLight,
                          AppColors.info,
                          icon: Icons.badge_outlined,
                        ),
                        merchantProfilePill(
                          l10n.merchantProfileActive,
                          AppColors.surfaceLight,
                          AppColors.info,
                          icon: Icons.circle,
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 20),
          Row(
            children: [
              Expanded(
                child: merchantProfileProfileMetric(
                  icon: Icons.campaign_outlined,
                  value: '142',
                  label: l10n.merchantProfileMonthlyAds,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: merchantProfileProfileMetric(
                  icon: Icons.storefront_outlined,
                  value: '18',
                  label: l10n.merchantProfileStores,
                  onTap: () {
                    onSupervisedMerchantsTap?.call();
                    Navigator.of(context).push(
                      MaterialPageRoute<void>(
                        builder: (_) => const SupervisedMerchantsScreen(),
                      ),
                    );
                  },
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

Widget merchantProfileProfileMetric({
  required IconData icon,
  required String value,
  required String label,
  VoidCallback? onTap,
}) {
  return Material(
    color: AppColors.background,
    borderRadius: BorderRadius.circular(12),
    child: InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(12),
      child: Container(
        constraints: const BoxConstraints(minHeight: 62),
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
        child: Column(
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                MotionIcon(icon, size: 14, color: AppColors.info),
                const SizedBox(width: 5),
                CountText(
                  value,
                  style: TextStyle(
                    color: AppColors.ink,
                    fontSize: 17,
                    fontWeight: FontWeight.w900,
                  ),
                ),
                if (onTap != null) ...[
                  const SizedBox(width: 4),
                  MotionIcon(Icons.arrow_forward_ios,
                      size: 10, color: AppColors.info),
                ],
              ],
            ),
            Text(
              label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              textAlign: TextAlign.center,
              style: TextStyle(
                color: AppColors.textSecondary,
                fontSize: 11,
              ),
            ),
          ],
        ),
      ),
    ),
  );
}
