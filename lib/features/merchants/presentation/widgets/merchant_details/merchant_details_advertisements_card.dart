import 'package:flutter/material.dart';
import 'package:barwah_app/core/theme/app_colors.dart';
import 'package:barwah_app/features/merchants/domain/entities/merchant_entity.dart';
import 'package:barwah_app/l10n/app_localizations.dart';
import 'package:barwah_app/core/widgets/motion_icon.dart';
import 'package:barwah_app/features/merchants/presentation/widgets/merchant_details/merchant_details_parts.dart';

class MerchantDetailsAdvertisementsCard extends StatelessWidget {
  const MerchantDetailsAdvertisementsCard({super.key, 
    required this.l10n,
    required this.isArabic,
    required this.merchant,
    required this.openProducts,
    required this.openProduct,
    required this.advertisementStatus,
  });

  final AppLocalizations l10n;
  final bool isArabic;
  final MerchantEntity merchant;
  final void Function(AppLocalizations, bool) openProducts;
  final void Function(MerchantAdvertisement) openProduct;
  final MerchantAdvertisementStatus Function(MerchantAdvertisement) advertisementStatus;

  @override
  Widget build(BuildContext context) {
    final ads = merchant.recentAdvertisements;
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: merchantDetailsCardDecoration(),
      child: Column(
        children: [
          merchantDetailsSectionHeading(
            l10n.merchantInfoFieldAds,
            Icons.directions_car_outlined,
            trailing: l10n.merchantInfoShowAll(merchant.adsCount.toString()),
            onTrailingTap: () => openProducts(l10n, isArabic),
          ),
          const SizedBox(height: 12),
          if (ads.isEmpty)
            Padding(
              padding: const EdgeInsets.all(16),
              child: Text(l10n.merchantInfoNoAds),
            )
          else
            ...ads.map(
              (ad) => GestureDetector(
                onTap: () => openProduct(ad),
                child: Container(
                margin: const EdgeInsets.only(bottom: 8),
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  color: AppColors.surfaceLight,
                  borderRadius: BorderRadius.circular(11),
                ),
                child: Row(
                  children: [
                    Container(
                      width: 38,
                      height: 38,
                      decoration: BoxDecoration(
                        color: AppColors.cardBorder,
                        borderRadius: BorderRadius.circular(9),
                      ),
                      child: MotionIcon(
                        merchant.adsIcon,
                        color: AppColors.ink,
                        size: 20,
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.end,
                        children: [
                          Text(
                            ad.getTitle(isArabic),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            textAlign: TextAlign.end,
                            style: TextStyle(
                              color: AppColors.ink,
                              fontSize: 12,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                          Text(
                            '${ad.reference} • ${ad.price} ${l10n.finRequestCurrency}',
                            textAlign: TextAlign.end,
                            style: TextStyle(
                              color: AppColors.textSecondary,
                              fontSize: 9,
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(width: 8),
                    merchantDetailsBadge(
                      merchantDetailsAdvertisementStatusLabel(l10n, advertisementStatus(ad)),
                      merchantDetailsAdvertisementStatusBackground(
                        advertisementStatus(ad),
                      ),
                      merchantDetailsAdvertisementStatusForeground(
                        advertisementStatus(ad),
                      ),
                    ),
                  ],
                ),
              ),
              ),
            ),
        ],
      ),
    );
  }
}
