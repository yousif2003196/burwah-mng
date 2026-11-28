import 'package:flutter/material.dart';

import 'package:barwah_app/core/theme/app_colors.dart';
import 'package:barwah_app/features/products/domain/entities/product_review.dart';
import 'package:barwah_app/l10n/app_localizations.dart';
import 'package:barwah_app/features/products/presentation/widgets/product_suspension_action_sheet.dart';

class ProductReviewActionDecision {
  final ProductReviewStatus status;
  final String? note;
  final bool notifyMerchant;

  const ProductReviewActionDecision({
    required this.status,
    this.note,
    this.notifyMerchant = false,
  });
}

class ProductReviewDialogs {
  const ProductReviewDialogs._();

  static Future<ProductReviewActionDecision?> requestDecision(
    BuildContext context, {
    required ProductReview product,
    required ProductReviewStatus status,
  }) async {
    final l10n = AppLocalizations.of(context)!;
    final isArabic = l10n.localeName.startsWith('ar');
    final title = isArabic ? product.titleAr : product.titleEn;
    if (status == ProductReviewStatus.suspended) {
      return showModalBottomSheet<ProductReviewActionDecision>(
        context: context,
        isScrollControlled: true,
        useSafeArea: true,
        backgroundColor: Colors.transparent,
        builder: (_) => ProductSuspensionActionSheet(
          product: product,
          isArabic: isArabic,
        ),
      );
    }
    if (status == ProductReviewStatus.rejected ||
        status == ProductReviewStatus.hidden) {
      final isRejection = status == ProductReviewStatus.rejected;
      final dialogTitle = isRejection
          ? l10n.productRejectConfirmTitle
          : l10n.productHideConfirmTitle;
      final reasonHint = isRejection
          ? l10n.productRejectReasonHint
          : l10n.productHideReasonHint;
      final reasonRequired = isRejection
          ? l10n.productRejectReasonRequired
          : l10n.productHideReasonRequired;
      var reasonError = false;
      var reason = '';
      final note = await showDialog<String>(
        context: context,
        builder: (dialogContext) => StatefulBuilder(
          builder: (context, setDialogState) => AlertDialog(
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(16),
            ),
            title: Text(dialogTitle),
            content: TextField(
              autofocus: true,
              maxLines: 3,
              onChanged: (value) {
                reason = value;
                if (reasonError && value.trim().isNotEmpty) {
                  setDialogState(() => reasonError = false);
                }
              },
              decoration: InputDecoration(
                hintText: reasonHint,
                errorText: reasonError ? reasonRequired : null,
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(12),
                ),
              ),
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(dialogContext),
                child: Text(l10n.productCancelAction),
              ),
              FilledButton(
                style: FilledButton.styleFrom(
                  backgroundColor: AppColors.danger,
                ),
                onPressed: () {
                  if (reason.trim().isEmpty) {
                    setDialogState(() => reasonError = true);
                    return;
                  }
                  Navigator.pop(dialogContext, reason.trim());
                },
                child: Text(l10n.productConfirmAction),
              ),
            ],
          ),
        ),
      );
      return note == null
          ? null
          : ProductReviewActionDecision(status: status, note: note);
    }

    final isApproval = status == ProductReviewStatus.approved;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        title: Text(
          isApproval
              ? l10n.productAcceptConfirmTitle
              : l10n.productHideConfirmTitle,
        ),
        content: Text(
          isApproval
              ? l10n.productAcceptConfirmMessage(title)
              : l10n.productHideConfirmMessage(title),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: Text(l10n.productCancelAction),
          ),
          FilledButton(
            style: FilledButton.styleFrom(
              backgroundColor:
                  isApproval
            ? AppColors.success
            : (AppColors.isDark
                ? AppColors.surfaceHighlight
                : AppColors.textSecondary),
            ),
            onPressed: () => Navigator.pop(dialogContext, true),
            child: Text(l10n.productConfirmAction),
          ),
        ],
      ),
    );
    return confirmed == true
        ? ProductReviewActionDecision(status: status)
        : null;
  }
}
