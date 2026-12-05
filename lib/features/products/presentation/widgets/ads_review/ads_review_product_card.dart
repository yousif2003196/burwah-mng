import 'package:flutter/material.dart';
import 'package:barwah_app/core/widgets/motion.dart';
import 'package:barwah_app/core/theme/app_colors.dart';
import 'package:barwah_app/features/products/domain/entities/product_review.dart';
import 'package:barwah_app/l10n/app_localizations.dart';
import 'package:barwah_app/core/widgets/motion_icon.dart';
import 'package:barwah_app/features/products/presentation/widgets/ads_review/ads_review_filters.dart';
import 'package:barwah_app/core/auth/supervisor_scope.dart';

class AdsReviewProductCard extends StatelessWidget {
  const AdsReviewProductCard({super.key, 
    required this.product,
    required this.order,
    required this.isArabic,
    required this.l10n,
    required this.openDetails,
    required this.iconFor,
    required this.categoryLabel,
    required this.performAction,
    required this.restoreProduct,
    required this.hostContext,
  });

  final ProductReview product;
  final int order;
  final bool isArabic;
  final AppLocalizations l10n;
  final Future<void> Function(BuildContext, ProductReview, bool, AppLocalizations) openDetails;
  final IconData Function(ProductImageKind) iconFor;
  final String Function(ProductCategory, AppLocalizations) categoryLabel;
  final Future<bool> Function(BuildContext, ProductReview, ProductReviewStatus, AppLocalizations, {bool saveDetails}) performAction;
  final Future<void> Function(BuildContext, ProductReview, AppLocalizations) restoreProduct;
  final BuildContext hostContext;

  @override
  Widget build(BuildContext context) {
    final isPending = product.status == ProductReviewStatus.pending;
    final title = isArabic ? product.titleAr : product.titleEn;
    final merchant = isArabic ? product.merchantNameAr : product.merchantNameEn;
    final price = isArabic ? product.priceAr : product.priceEn;

    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.all(13),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: AppColors.cardBorder),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              CircleAvatar(
                radius: 12,
                backgroundColor: AppColors.surfaceHighlight,
                child: CountText(
                  '$order',
                  style: TextStyle(
                    color: AppColors.ink,
                    fontSize: 10,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ),
              const SizedBox(width: 7),
              Text(
                product.reference,
                style: TextStyle(
                  color: AppColors.textSecondary,
                  fontSize: 10,
                ),
              ),
              const Spacer(),
              MotionIcon(
                Icons.access_time,
                size: 13,
                color: AppColors.textMuted,
              ),
              const SizedBox(width: 4),
              Text(
                _receivedAgo(hostContext, product.receivedMinutesAgo),
                style: TextStyle(
                  color: AppColors.textSecondary,
                  fontSize: 10,
                ),
              ),
            ],
          ),
          if (product.editRequested) ...[
            const SizedBox(height: 8),
            Container(
              width: double.infinity,
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
              decoration: BoxDecoration(
                color: AppColors.warningLight,
                borderRadius: BorderRadius.circular(10),
                border: Border.all(color: AppColors.warningBorder),
              ),
              child: Text(
                isArabic
                    ? 'بانتظار تعديل المعلن${(product.decisionNote ?? '').isEmpty ? '' : ' — ${product.decisionNote!.replaceFirst('طلب تعديل: ', '')}'}'
                    : 'Waiting for the seller to edit',
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(fontSize: 11, color: AppColors.warningDark, fontWeight: FontWeight.w700),
              ),
            ),
          ],
          const SizedBox(height: 10),
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              InkWell(
                onTap: () => openDetails(hostContext, product, isArabic, l10n),
                borderRadius: BorderRadius.circular(12),
                child: Container(
                  width: 86,
                  height: 82,
                  decoration: BoxDecoration(
                    color: AppColors.surfaceHighlight,
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Stack(
                    children: [
                      if (product.imageUrls.isNotEmpty)
                        Positioned.fill(
                          child: ClipRRect(
                            borderRadius: BorderRadius.circular(12),
                            child: Image.network(
                              product.imageUrls.first,
                              fit: BoxFit.cover,
                              errorBuilder: (_, __, ___) => Center(
                                child: MotionIcon(
                                  iconFor(product.imageKind),
                                  color: AppColors.ink,
                                  size: 38,
                                ),
                              ),
                            ),
                          ),
                        )
                      else
                        Center(
                          child: MotionIcon(
                            iconFor(product.imageKind),
                            color: AppColors.ink,
                            size: 38,
                          ),
                        ),
                      PositionedDirectional(
                        end: 4,
                        bottom: 4,
                        child: Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 5,
                            vertical: 3,
                          ),
                          decoration: BoxDecoration(
                            gradient: AppColors.blueFill,
                            border: AppColors.blueEdge,
                            boxShadow: AppColors.blueGlow,
                            color: AppColors.primaryDark,
                            borderRadius: BorderRadius.circular(8),
                          ),
                          child: Text(
                            l10n.adsImageCount(product.photoCount.toString()),
                            style: const TextStyle(
                              color: Colors.white,
                              fontSize: 8,
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Wrap(
                      alignment: WrapAlignment.start,
                      spacing: 5,
                      runSpacing: 4,
                      children: [
                        if (product.isFeatured)
                          _FeaturedTag(label: l10n.productFeaturedBadge),
                        AdsReviewCategoryTag(label: product.categoryName ?? categoryLabel(product.category, l10n)),
                        AdsReviewCategoryTag(label: product.condition == ProductCondition.used
                              ? l10n.productConditionUsed
                              : l10n.productConditionNew),
                      ],
                    ),
                    const SizedBox(height: 5),
                    Text(
                      title,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      textAlign: TextAlign.start,
                      style: TextStyle(
                        color: AppColors.textPrimary,
                        fontSize: 14,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    if (!isPending &&
                        (product.decisionNote ?? '').trim().isNotEmpty) ...[
                      const SizedBox(height: 4),
                      Text(
                        '${isArabic ? 'السبب' : 'Reason'}: ${product.decisionNote}',
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        textAlign: TextAlign.start,
                        style: TextStyle(
                          color: AppColors.textSecondary,
                          fontSize: 10,
                        ),
                      ),
                    ],
                    const SizedBox(height: 7),
                    Row(
                      children: [
                        CircleAvatar(
                          radius: 10,
                          backgroundColor: AppColors.primaryDark,
                          child: MotionIcon(
                            Icons.person,
                            size: 13,
                            color: Colors.white,
                          ),
                        ),
                        const SizedBox(width: 5),
                        Expanded(
                          child: Text(
                            merchant,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              color: AppColors.textSecondary,
                              fontSize: 10,
                            ),
                          ),
                        ),
                        CountText(
                          price,
                          style: TextStyle(
                            color: AppColors.ink,
                            fontSize: 12,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          InkWell(
            onTap: () => openDetails(hostContext, product, isArabic, l10n),
            borderRadius: BorderRadius.circular(8),
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 4),
              child: Row(
                children: [
                  MotionIcon(
                    Icons.touch_app_outlined,
                    size: 15,
                    color: AppColors.textMuted,
                  ),
                  const SizedBox(width: 5),
                  Expanded(
                    child: Text(
                      l10n.productReviewImagesHint,
                      style: TextStyle(
                        color: AppColors.textSecondary,
                        fontSize: 9,
                      ),
                    ),
                  ),
                  MotionIcon(
                    Icons.chevron_right,
                    size: 18,
                    color: AppColors.textMuted,
                  ),
                ],
              ),
            ),
          ),
          if (isPending) ...[
            const SizedBox(height: 8),
            LayoutBuilder(
              builder: (hostContext, constraints) {
                const spacing = 7.0;
                final buttonWidth = (constraints.maxWidth - spacing) / 2;
                return Wrap(
                  spacing: spacing,
                  runSpacing: 7,
                  children: [
                    if (context.can(Permission.accept)) SizedBox(
                      width: buttonWidth,
                      child: _ActionButton(label: l10n.productAcceptAction, icon: Icons.check_circle_outline, background: AppColors.successDark, foreground: Colors.white, onPressed: () => performAction(
                          hostContext,
                          product,
                          ProductReviewStatus.approved,
                          l10n,
                        )),
                    ),
                    if (context.can(Permission.hold)) SizedBox(
                      width: buttonWidth,
                      child: _ActionButton(label: l10n.productHideAction, icon: Icons.visibility_off_outlined, background: AppColors.surfaceLight, foreground: AppColors.textSecondary, onPressed: () => performAction(
                          hostContext,
                          product,
                          ProductReviewStatus.hidden,
                          l10n,
                        )),
                    ),
                    if (context.can(Permission.suspend)) SizedBox(
                      width: buttonWidth,
                      child: _ActionButton(label: l10n.productSuspendAction, icon: Icons.pause_circle_outline, background: AppColors.warningBorder, foreground: AppColors.warningDark, onPressed: () => performAction(
                          hostContext,
                          product,
                          ProductReviewStatus.suspended,
                          l10n,
                        )),
                    ),
                    if (context.can(Permission.reject)) SizedBox(
                      width: buttonWidth,
                      child: _ActionButton(label: l10n.productRejectAction, icon: Icons.cancel_outlined, background: AppColors.dangerBorder, foreground: AppColors.dangerDark, onPressed: () => performAction(
                          hostContext,
                          product,
                          ProductReviewStatus.rejected,
                          l10n,
                        )),
                    ),
                  ],
                );
              },
            ),
          ] else ...[
            const SizedBox(height: 7),
            Row(
              children: [
                _StatusTag(status: product.status, l10n: l10n),
                const Spacer(),
                TextButton.icon(
                  onPressed: () => restoreProduct(hostContext, product, l10n),
                  icon: const MotionIcon(Icons.restart_alt, size: 17),
                  label: Text(isArabic ? 'إعادة للمراجعة' : 'Return to review'),
                ),
              ],
            ),
          ],
        ],
      ),
    );
  }
}

class _ActionButton extends StatelessWidget {
  const _ActionButton({
    required this.label,
    required this.icon,
    required this.background,
    required this.foreground,
    required this.onPressed,
  });

  final String label;
  final IconData icon;
  final Color background;
  final Color foreground;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: 42,
      child: FilledButton.icon(
        onPressed: onPressed,
        icon: MotionIcon(icon, size: 15),
        label: Text(
          label,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: const TextStyle(fontSize: 10, fontWeight: FontWeight.w600),
        ),
        style: FilledButton.styleFrom(
          backgroundColor: background,
          foregroundColor: foreground,
          padding: const EdgeInsets.symmetric(horizontal: 5),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(11),
          ),
        ),
      ),
    );
  }
}

class _StatusTag extends StatelessWidget {
  const _StatusTag({
    required this.status,
    required this.l10n,
  });

  final ProductReviewStatus status;
  final AppLocalizations l10n;

  @override
  Widget build(BuildContext context) {
    final (label, color, background) = switch (status) {
      ProductReviewStatus.pending => (
          l10n.productPendingAdsCount,
          AppColors.info,
          AppColors.infoLight,
        ),
      ProductReviewStatus.approved => (
          l10n.productStatusApproved,
          AppColors.success,
          AppColors.successBorder,
        ),
      ProductReviewStatus.hidden => (
          l10n.productStatusHidden,
          AppColors.textSecondary,
          AppColors.surfaceLight,
        ),
      ProductReviewStatus.rejected => (
          l10n.productStatusRejected,
          AppColors.danger,
          AppColors.dangerBorder,
        ),
      ProductReviewStatus.suspended => (
          l10n.productStatusSuspended,
          AppColors.warningDark,
          AppColors.warningBorder,
        ),
    };
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 5),
      decoration: BoxDecoration(
        color: background,
        borderRadius: BorderRadius.circular(12),
      ),
      child: Text(
        label,
        style: TextStyle(
          color: color,
          fontSize: 10,
          fontWeight: FontWeight.w600,
        ),
      ),
    );
  }
}

class _FeaturedTag extends StatelessWidget {
  const _FeaturedTag({
    required this.label,
  });

  final String label;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 4),
      decoration: BoxDecoration(
        color: AppColors.warningBorder,
        borderRadius: BorderRadius.circular(10),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          MotionIcon(Icons.star, size: 11, color: AppColors.warningDark),
          const SizedBox(width: 3),
          Text(
            label,
            style: TextStyle(
              color: AppColors.warningDark,
              fontSize: 8,
              fontWeight: FontWeight.w700,
            ),
          ),
        ],
      ),
    );
  }
}

class AdsReviewSmallTag extends StatelessWidget {
  const AdsReviewSmallTag({super.key, 
    required this.label,
  });

  final String label;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 5),
      decoration: BoxDecoration(
        color: AppColors.infoDark,
        borderRadius: BorderRadius.circular(14),
      ),
      child: Text(
        label,
        style: const TextStyle(color: Colors.white, fontSize: 9),
      ),
    );
  }
}

/// "A minute / an hour / a day ago" instead of always counting minutes.
String _receivedAgo(BuildContext context, int minutes) {
  final arabic = Localizations.localeOf(context).languageCode == 'ar';
  if (minutes < 1) return arabic ? 'الآن' : 'Just now';
  if (minutes < 60) {
    if (!arabic) return minutes == 1 ? '1 minute ago' : '$minutes minutes ago';
    return switch (minutes) {
      1 => 'منذ دقيقة',
      2 => 'منذ دقيقتين',
      <= 10 => 'منذ $minutes دقائق',
      _ => 'منذ $minutes دقيقة',
    };
  }
  final hours = minutes ~/ 60;
  if (hours < 24) {
    if (!arabic) return hours == 1 ? '1 hour ago' : '$hours hours ago';
    return switch (hours) {
      1 => 'منذ ساعة',
      2 => 'منذ ساعتين',
      <= 10 => 'منذ $hours ساعات',
      _ => 'منذ $hours ساعة',
    };
  }
  final days = hours ~/ 24;
  if (!arabic) return days == 1 ? '1 day ago' : '$days days ago';
  return switch (days) {
    1 => 'منذ يوم',
    2 => 'منذ يومين',
    <= 10 => 'منذ $days أيام',
    _ => 'منذ $days يوم',
  };
}
