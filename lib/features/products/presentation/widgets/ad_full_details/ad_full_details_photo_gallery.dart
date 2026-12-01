import 'package:flutter/material.dart';
import 'package:barwah_app/core/widgets/motion.dart';
import 'package:barwah_app/core/theme/app_colors.dart';
import 'package:barwah_app/core/theme/app_palette.dart';
import 'package:barwah_app/features/products/domain/entities/product_review.dart';
import 'package:barwah_app/l10n/app_localizations.dart';
import 'package:barwah_app/core/widgets/motion_icon.dart';
import 'package:barwah_app/features/products/presentation/widgets/ad_full_details/ad_full_details_parts.dart';

class AdFullDetailsPhotoGallery extends StatelessWidget {
  const AdFullDetailsPhotoGallery({super.key, 
    required this.l10n,
    required this.product,
    required this.openPhotoViewer,
    required this.selectedPhotoIndex,
    required this.isArabic,
    required this.hostContext,
  });

  final AppLocalizations l10n;
  final ProductReview product;
  final void Function(ProductReview) openPhotoViewer;
  final int selectedPhotoIndex;
  final bool isArabic;
  final BuildContext hostContext;

  @override
  Widget build(BuildContext context) {
    return ClipRRect(
      borderRadius: BorderRadius.circular(16),
      child: AspectRatio(
        aspectRatio: 1.05,
        child: Stack(
          fit: StackFit.expand,
          children: [
            DecoratedBox(
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                  colors: [
                    AppColors.primaryDark,
                    AppColors.infoDark,
                    adFullDetailsAccent(product.imageKind),
                  ],
                ),
              ),
            ),
            Positioned(
              left: -30,
              right: -20,
              top: 100,
              bottom: 42,
              child: Transform.rotate(
                angle: -0.16,
                child: Container(
                  decoration: BoxDecoration(
                    color: AppColors.infoDark,
                    borderRadius: BorderRadius.circular(24),
                    border: Border.all(
                      color: AppColors.info,
                      width: 2,
                    ),
                    boxShadow: [
                      BoxShadow(
                        color: AppColors.textMuted,
                        blurRadius: 20,
                        offset: Offset(0, 12),
                      ),
                    ],
                  ),
                  child: Center(
                    child: MotionIcon(
                      adFullDetailsIcon(product.imageKind),
                      size: 130,
                      color: Colors.white.withValues(alpha: 0.78),
                    ),
                  ),
                ),
              ),
            ),
            if (product.imageUrls.isNotEmpty)
              Positioned.fill(
                child: GestureDetector(
                  onTap: () => openPhotoViewer(product),
                  child: Container(
                    color: Colors.black,
                    child: Image.network(
                      product.imageUrls[
                          selectedPhotoIndex.clamp(0, product.imageUrls.length - 1)],
                      fit: BoxFit.contain,
                      loadingBuilder: (hostContext, child, progress) =>
                          progress == null
                              ? child
                              : const Center(child: CircularProgressIndicator()),
                      errorBuilder: (_, __, ___) => const Center(
                        child: Icon(Icons.broken_image_outlined,
                            color: Colors.white70, size: 48),
                      ),
                    ),
                  ),
                ),
              ),
            PositionedDirectional(
              top: 10,
              start: 10,
              child: adFullDetailsPhotoPill(
                l10n.productPhotoAdOriginal,
                Icons.verified,
              ),
            ),
            PositionedDirectional(
              top: 10,
              end: 10,
              child: adFullDetailsPhotoPill(
                l10n.productPhotoQualityCheck,
                Icons.search,
              ),
            ),
            PositionedDirectional(
              bottom: 10,
              start: 10,
              end: 10,
              child: Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 12,
                  vertical: 10,
                ),
                decoration: BoxDecoration(
                  color: AppColors.surface.withValues(alpha: 0.95),
                  borderRadius: BorderRadius.circular(14),
                ),
                child: Row(
                  children: [
                    CircleAvatar(
                      radius: 12,
                      backgroundColor: AppColors.infoBorder,
                      child: Text(
                        isArabic ? 'س' : 'S',
                        style: TextStyle(
                          color: AppColors.info,
                          fontSize: 10,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ),
                    const SizedBox(width: 7),
                    Expanded(
                      child: FittedBox(fit: BoxFit.scaleDown, alignment: AlignmentDirectional.centerStart, child: CountText(
                        '${l10n.productSellerLabel} ${isArabic ? product.merchantNameAr : product.merchantNameEn}',
                        maxLines: 1,
 softWrap: false,
                        style: TextStyle(
                          color: AppColors.ink,
                          fontSize: 10,
                        ),
                      )),
                    ),
                    MotionIcon(Icons.verified, color: AppColors.info, size: 15),
                    const SizedBox(width: 4),
                    Text(
                      l10n.productSellerVerified,
                      style: TextStyle(
                        color: AppColors.info,
                        fontSize: 9,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

Widget adFullDetailsPhotoPill(String label, IconData icon) {
  return Container(
    padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 6),
    decoration: BoxDecoration(
      color: AppPalette.overlayDD102A48,
      borderRadius: BorderRadius.circular(16),
    ),
    child: Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        MotionIcon(icon, color: Colors.white, size: 13),
        const SizedBox(width: 4),
        Text(
          label,
          style: const TextStyle(color: Colors.white, fontSize: 9),
        ),
      ],
    ),
  );
}

Color adFullDetailsAccent(ProductImageKind kind) => switch (kind) {
      ProductImageKind.watch => AppColors.info,
      ProductImageKind.appliance => AppColors.textMuted,
      ProductImageKind.camera => AppColors.textPrimary,
      ProductImageKind.phone => AppColors.textSecondary,
      ProductImageKind.fragrance => AppColors.textSecondary,
      ProductImageKind.tool => AppColors.textSecondary,
    };
