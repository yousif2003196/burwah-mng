import 'package:flutter/material.dart';
import 'package:barwah_app/core/widgets/motion.dart';
import 'package:barwah_app/core/theme/app_colors.dart';
import 'package:barwah_app/features/products/domain/entities/product_review.dart';
import 'package:barwah_app/features/products/presentation/screens/product_ad_full_details_screen.dart';
import 'package:barwah_app/l10n/app_localizations.dart';
import 'package:barwah_app/core/widgets/motion_icon.dart';
import 'package:barwah_app/features/products/presentation/widgets/review_details/review_details_main_product_image.dart';

class ReviewDetailsProductSummary extends StatelessWidget {
  const ReviewDetailsProductSummary({super.key, 
    required this.l10n,
    required this.product,
    required this.title,
    required this.merchant,
    required this.price,
    required this.isArabic,
    required this.onSubmit,
    required this.hostContext,
  });

  final AppLocalizations l10n;
  final ProductReview product;
  final String title;
  final String merchant;
  final String price;
  final bool isArabic;
  final Future<void> Function(ProductReview product, ProductReviewStatus status) onSubmit;
  final BuildContext hostContext;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(17),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.035),
            blurRadius: 10,
            offset: const Offset(0, 3),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          ClipRRect(
            borderRadius: BorderRadius.circular(13),
            child: AspectRatio(
              aspectRatio: 1.16,
              child: ReviewDetailsMainProductImage(l10n: l10n, product: product),
            ),
          ),
          const SizedBox(height: 12),
          Text(
            title,
            textAlign: TextAlign.start,
            style: TextStyle(
              color: AppColors.ink,
              fontWeight: FontWeight.bold,
              fontSize: 17,
              height: 1.35,
            ),
          ),
          const SizedBox(height: 5),
          Row(
            children: [
              MotionIcon(
                Icons.person_pin_circle_outlined,
                color: AppColors.textSecondary,
                size: 16,
              ),
              const SizedBox(width: 4),
              Text(
                l10n.productSellerLabel,
                style: TextStyle(
                  color: AppColors.textSecondary,
                  fontSize: 10,
                ),
              ),
              Expanded(
                child: Text(
                  merchant,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    color: AppColors.ink,
                    fontSize: 11,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
              MotionIcon(Icons.verified, color: AppColors.info, size: 15),
              const SizedBox(width: 3),
              Text(
                l10n.productSellerVerified,
                style: TextStyle(color: AppColors.info, fontSize: 9),
              ),
            ],
          ),
          if ((product.sellerEmail ?? '').isNotEmpty) ...[
            const SizedBox(height: 5),
            Row(
              children: [
                MotionIcon(
                  Icons.alternate_email,
                  color: AppColors.textSecondary,
                  size: 16,
                ),
                const SizedBox(width: 4),
                Text(
                  isArabic ? 'بريد المعلن: ' : 'Advertiser email: ',
                  style: TextStyle(
                    color: AppColors.textSecondary,
                    fontSize: 10,
                  ),
                ),
                Expanded(
                  child: SelectableText(
                    product.sellerEmail!,
                    maxLines: 1,
                    style: TextStyle(
                      color: AppColors.ink,
                      fontSize: 11,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
              ],
            ),
          ],
          const SizedBox(height: 10),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
            decoration: BoxDecoration(
              color: AppColors.surfaceLight,
              borderRadius: BorderRadius.circular(12),
            ),
            child: Row(
              children: [
                Text(
                  l10n.productDetailsPrice,
                  style: TextStyle(
                    color: AppColors.textSecondary,
                    fontSize: 11,
                  ),
                ),
                const Spacer(),
                CountText(
                  price,
                  style: TextStyle(
                    color: AppColors.ink,
                    fontSize: 19,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 10),
          Material(
            color: AppColors.surfaceHighlight,
            borderRadius: BorderRadius.circular(12),
            child: InkWell(
              borderRadius: BorderRadius.circular(12),
              onTap: () => Navigator.of(hostContext).push<void>(
                MaterialPageRoute<void>(
                  builder: (_) => ProductAdFullDetailsScreen(
                    product: product,
                    isArabic: isArabic,
                    onSubmit: onSubmit,
                  ),
                ),
              ),
              child: Padding(
                padding:
                    const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                child: Row(
                  children: [
                    MotionIcon(Icons.visibility, color: AppColors.info),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            l10n.productViewFullAd,
                            style: TextStyle(
                              color: AppColors.ink,
                              fontWeight: FontWeight.bold,
                              fontSize: 12,
                            ),
                          ),
                          Text(
                            l10n.productViewFullAdHint,
                            style: TextStyle(
                              color: AppColors.textSecondary,
                              fontSize: 9,
                            ),
                          ),
                        ],
                      ),
                    ),
                    MotionIcon(Icons.arrow_back, color: AppColors.info),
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
