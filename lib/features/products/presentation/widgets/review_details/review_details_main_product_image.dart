import 'package:flutter/material.dart';
import 'package:barwah_app/core/theme/app_colors.dart';
import 'package:barwah_app/core/theme/app_palette.dart';
import 'package:barwah_app/features/products/domain/entities/product_review.dart';
import 'package:barwah_app/l10n/app_localizations.dart';
import 'package:barwah_app/core/widgets/motion_icon.dart';

class ReviewDetailsMainProductImage extends StatelessWidget {
  const ReviewDetailsMainProductImage({super.key, 
    required this.l10n,
    required this.product,
  });

  final AppLocalizations l10n;
  final ProductReview product;

  @override
  Widget build(BuildContext context) {
    return Container(
      color: AppColors.surfaceHighlight,
      child: Stack(
        fit: StackFit.expand,
        children: [
          DecoratedBox(
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: [
                  AppColors.surfaceLight,
                  AppColors.cardBorder,
                  reviewDetailsImageAccent(product.imageKind).withValues(alpha: 0.48),
                ],
              ),
            ),
          ),
          Center(
            child: Container(
              width: 154,
              height: 126,
              decoration: BoxDecoration(
                color: AppColors.background,
                borderRadius: BorderRadius.circular(10),
                border: Border.all(color: Colors.white, width: 4),
                boxShadow: [
                  BoxShadow(
                    color: Colors.black.withValues(alpha: 0.14),
                    blurRadius: 12,
                    offset: const Offset(0, 7),
                  ),
                ],
              ),
              child: Center(
                child: MotionIcon(
                  reviewDetailsIconFor(product.imageKind),
                  size: 70,
                  color: reviewDetailsImageAccent(product.imageKind),
                ),
              ),
            ),
          ),
          if (product.imageUrls.isNotEmpty)
            Positioned.fill(
              child: Image.network(
                product.imageUrls.first,
                fit: BoxFit.cover,
                errorBuilder: (_, __, ___) => const SizedBox.shrink(),
              ),
            ),
          PositionedDirectional(
            top: 10,
            start: 10,
            child: reviewDetailsImagePill(
              l10n.productInvoiceAttached,
              Icons.receipt_long_outlined,
            ),
          ),
          PositionedDirectional(
            top: 10,
            end: 10,
            child: reviewDetailsImagePill(
              l10n.productImageQualityChecked,
              Icons.photo_camera_back_outlined,
            ),
          ),
          PositionedDirectional(
            bottom: 10,
            start: 10,
            child: reviewDetailsImagePill(
              product.condition == ProductCondition.used
                  ? l10n.productConditionUsed
                  : l10n.productConditionNew,
              Icons.verified,
              light: true,
            ),
          ),
          PositionedDirectional(
            bottom: 10,
            end: 10,
            child: reviewDetailsImagePill(
              '${product.photoCount} ${l10n.productDetailsPhotos}',
              Icons.photo_library_outlined,
            ),
          ),
        ],
      ),
    );
  }
}

Widget reviewDetailsImagePill(String label, IconData icon, {bool light = false}) {
  final foreground = light ? AppColors.primaryDark : Colors.white;
  final background =
      light ? Colors.white.withValues(alpha: 0.92) : AppPalette.overlayDD102A48;
  return Container(
    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
    decoration: BoxDecoration(
      color: background,
      borderRadius: BorderRadius.circular(16),
    ),
    child: Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        MotionIcon(icon, color: foreground, size: 13),
        const SizedBox(width: 4),
        Text(
          label,
          style: TextStyle(
            color: foreground,
            fontSize: 8,
            fontWeight: FontWeight.w600,
          ),
        ),
      ],
    ),
  );
}

Color reviewDetailsImageAccent(ProductImageKind kind) => switch (kind) {
      ProductImageKind.watch => AppColors.textSecondary,
      ProductImageKind.appliance => AppColors.textSecondary,
      ProductImageKind.camera => AppColors.primaryDark,
      ProductImageKind.phone => AppColors.textSecondary,
      ProductImageKind.fragrance => AppColors.warning,
      ProductImageKind.tool => AppColors.textSecondary,
    };

IconData reviewDetailsIconFor(ProductImageKind kind) => switch (kind) {
      ProductImageKind.watch => Icons.watch_outlined,
      ProductImageKind.appliance => Icons.kitchen_outlined,
      ProductImageKind.camera => Icons.camera_alt_outlined,
      ProductImageKind.phone => Icons.phone_iphone,
      ProductImageKind.fragrance => Icons.spa_outlined,
      ProductImageKind.tool => Icons.handyman_outlined,
    };
