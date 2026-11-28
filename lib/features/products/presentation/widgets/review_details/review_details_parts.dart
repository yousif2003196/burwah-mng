import 'package:flutter/material.dart';
import 'package:barwah_app/core/theme/app_colors.dart';
import 'package:barwah_app/features/products/domain/entities/product_review.dart';
import 'package:barwah_app/l10n/app_localizations.dart';
import 'package:barwah_app/core/widgets/motion_icon.dart';

Widget reviewDetailsReviewStatusStrip(AppLocalizations l10n, ProductReview product) {
  final isPending = product.status == ProductReviewStatus.pending;
  return Container(
    padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
    decoration: BoxDecoration(
      color: AppColors.surfaceLight,
      borderRadius: BorderRadius.circular(14),
    ),
    child: Row(
      children: [
        MotionIcon(Icons.circle, color: AppColors.info, size: 10),
        const SizedBox(width: 7),
        Expanded(
          child: Text(
            isPending
                ? l10n.productReviewSessionInProgress
                : reviewDetailsStatusLabel(product.status, l10n),
            style: TextStyle(
              color: AppColors.textSecondary,
              fontSize: 11,
              fontWeight: FontWeight.w600,
            ),
          ),
        ),
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 5),
          decoration: BoxDecoration(
            color: AppColors.cardBorder,
            borderRadius: BorderRadius.circular(14),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                product.reference,
                style: TextStyle(
                  color: AppColors.ink,
                  fontSize: 10,
                  fontWeight: FontWeight.bold,
                ),
              ),
              const SizedBox(width: 4),
              MotionIcon(
                Icons.verified,
                color: AppColors.info,
                size: 14,
              ),
            ],
          ),
        ),
      ],
    ),
  );
}

Widget reviewDetailsAuditChecklist(AppLocalizations l10n) {
  return Container(
    padding: const EdgeInsets.all(15),
    decoration: BoxDecoration(
      color: AppColors.surface,
      borderRadius: BorderRadius.circular(17),
    ),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            MotionIcon(
              Icons.fact_check_outlined,
              color: AppColors.info,
              size: 21,
            ),
            const SizedBox(width: 8),
            Expanded(
              child: Text(
                l10n.productAuditChecklistTitle,
                style: TextStyle(
                  color: AppColors.ink,
                  fontWeight: FontWeight.bold,
                  fontSize: 14,
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 12),
        reviewDetailsChecklistItem(
          l10n.productAuditPackagingTitle,
          l10n.productAuditPackagingHint,
        ),
        const SizedBox(height: 8),
        reviewDetailsChecklistItem(
          l10n.productAuditSerialTitle,
          l10n.productAuditSerialHint,
        ),
        const SizedBox(height: 8),
        reviewDetailsChecklistItem(
          l10n.productAuditDescriptionTitle,
          l10n.productAuditDescriptionHint,
        ),
      ],
    ),
  );
}

Widget reviewDetailsChecklistItem(String title, String hint) {
  return Container(
    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 11),
    decoration: BoxDecoration(
      color: AppColors.surfaceLight,
      borderRadius: BorderRadius.circular(13),
    ),
    child: Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        MotionIcon(
          Icons.check_box_rounded,
          color: AppColors.ink,
          size: 23,
        ),
        const SizedBox(width: 9),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                title,
                style: TextStyle(
                  color: AppColors.textPrimary,
                  fontWeight: FontWeight.bold,
                  fontSize: 12,
                ),
              ),
              const SizedBox(height: 3),
              Text(
                hint,
                style: TextStyle(
                  color: AppColors.textSecondary,
                  height: 1.35,
                  fontSize: 10,
                ),
              ),
            ],
          ),
        ),
      ],
    ),
  );
}

Widget reviewDetailsInstantPublishingNotice(AppLocalizations l10n) {
  return Container(
    padding: const EdgeInsets.all(14),
    decoration: BoxDecoration(
      color: AppColors.surfaceLight,
      borderRadius: BorderRadius.circular(16),
    ),
    child: Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        MotionIcon(Icons.bolt, color: AppColors.info, size: 25),
        const SizedBox(width: 10),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                l10n.productInstantPublishingTitle,
                style: TextStyle(
                  color: AppColors.ink,
                  fontSize: 13,
                  fontWeight: FontWeight.bold,
                ),
              ),
              const SizedBox(height: 4),
              Text(
                l10n.productInstantPublishingHint,
                style: TextStyle(
                  color: AppColors.textSecondary,
                  fontSize: 10,
                  height: 1.4,
                ),
              ),
            ],
          ),
        ),
      ],
    ),
  );
}

String reviewDetailsStatusLabel(ProductReviewStatus status, AppLocalizations l10n) =>
    switch (status) {
      ProductReviewStatus.pending => l10n.productReviewSessionInProgress,
      ProductReviewStatus.approved => l10n.productStatusApproved,
      ProductReviewStatus.hidden => l10n.productStatusHidden,
      ProductReviewStatus.rejected => l10n.productStatusRejected,
      ProductReviewStatus.suspended => l10n.productStatusSuspended,
    };
