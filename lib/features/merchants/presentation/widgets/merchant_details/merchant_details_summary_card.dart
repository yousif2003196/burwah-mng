import 'package:flutter/material.dart';
import 'package:barwah_app/core/widgets/motion.dart';
import 'package:barwah_app/core/theme/app_colors.dart';
import 'package:barwah_app/features/merchants/domain/entities/merchant_entity.dart';
import 'package:barwah_app/l10n/app_localizations.dart';
import 'package:barwah_app/core/widgets/motion_icon.dart';
import 'package:barwah_app/features/merchants/presentation/widgets/merchant_details/merchant_details_parts.dart';

class MerchantDetailsSummaryCard extends StatelessWidget {
  const MerchantDetailsSummaryCard({super.key, 
    required this.l10n,
    required this.isArabic,
    required this.merchant,
    required this.statusLabel,
    required this.isSuspended,
    required this.countAds,
  });

  final AppLocalizations l10n;
  final bool isArabic;
  final MerchantEntity merchant;
  final String Function(AppLocalizations) statusLabel;
  final bool isSuspended;
  final String Function(MerchantAdvertisementStatus) countAds;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: merchantDetailsCardDecoration(),
      child: Column(
        children: [
          Row(
            children: [
              Container(
                width: 64,
                height: 64,
                decoration: BoxDecoration(
                  color: AppColors.infoDark,
                  borderRadius: BorderRadius.circular(13),
                ),
                child: MotionIcon(
                  merchant.logoIcon ?? merchant.categoryIcon,
                  size: 34,
                  color: Colors.white,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    merchantDetailsBadge(
                      statusLabel(l10n),
                      isSuspended
                          ? AppColors.dangerLight
                          : AppColors.successBorder,
                      isSuspended ? AppColors.danger : AppColors.success,
                    ),
                    const SizedBox(height: 10),
                    Text(
                      merchant.getName(isArabic),
                      textAlign: TextAlign.end,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        color: AppColors.ink,
                        fontWeight: FontWeight.bold,
                        fontSize: 17,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      l10n.merchantInfoAccreditedCategory(
                        merchant.getCategory(isArabic),
                      ),
                      textAlign: TextAlign.end,
                      maxLines: 2,
                      style: TextStyle(
                        color: AppColors.textSecondary,
                        fontSize: 10,
                      ),
                    ),
                    const SizedBox(height: 6),
                    merchantDetailsMerchantTierBadge(l10n, merchant.isFeatured),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 16),
          Row(
            children: [
              merchantDetailsStatItem(
                icon: Icons.inventory_2_outlined,
                value: merchant.adsCount.toString(),
                label: l10n.merchantInfoTotalAds,
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  children: [
                    merchantDetailsBadge(
                      l10n.merchantInfoActiveAds(
                        (merchant.activeAdsCount ??
                                countAds(MerchantAdvertisementStatus.approved))
                            .toString(),
                      ),
                      AppColors.successBorder,
                      AppColors.success,
                    ),
                    const SizedBox(height: 5),
                    merchantDetailsBadge(
                      l10n.merchantInfoAdsUnderReview(
                        (merchant.underReviewAdsCount ??
                                countAds(
                                  MerchantAdvertisementStatus.underReview,
                                ))
                            .toString(),
                      ),
                      AppColors.warningBorder,
                      AppColors.warningDark,
                    ),
                  ],
                ),
              ),
              Container(
                width: 34,
                height: 34,
                decoration: BoxDecoration(
                  color: AppColors.infoLight,
                  borderRadius: BorderRadius.circular(9),
                ),
                child: MotionIcon(
                  Icons.query_stats,
                  color: AppColors.info,
                  size: 18,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

Widget merchantDetailsStatItem({
  required IconData icon,
  required String value,
  required String label,
}) {
  return Expanded(
    child: Row(
      children: [
        Container(
          width: 34,
          height: 34,
          decoration: BoxDecoration(
            color: AppColors.infoLight,
            borderRadius: BorderRadius.circular(9),
          ),
          child: MotionIcon(icon, color: AppColors.info, size: 18),
        ),
        const SizedBox(width: 6),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              CountText(value,
                  style: const TextStyle(
                      fontSize: 14, fontWeight: FontWeight.bold)),
              Text(
                label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                    color: AppColors.textSecondary, fontSize: 8),
              ),
            ],
          ),
        ),
      ],
    ),
  );
}

Widget merchantDetailsMerchantTierBadge(AppLocalizations l10n, bool isFeatured) {
  final foreground =
      isFeatured ? AppColors.warningDark : AppColors.textSecondary;
  return merchantDetailsBadge(
    isFeatured ? l10n.merchantFeaturedBadge : l10n.merchantStandardBadge,
    isFeatured ? AppColors.warningBorder : AppColors.surfaceLight,
    foreground,
  );
}
