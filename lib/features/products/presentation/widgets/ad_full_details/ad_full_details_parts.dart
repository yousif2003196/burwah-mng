import 'package:flutter/material.dart';
import 'package:barwah_app/core/widgets/motion.dart';
import 'package:barwah_app/core/theme/app_colors.dart';
import 'package:barwah_app/features/products/domain/entities/product_review.dart';
import 'package:barwah_app/l10n/app_localizations.dart';
import 'package:barwah_app/core/widgets/motion_icon.dart';

class AdFullDetailsInquiryCard extends StatelessWidget {
  const AdFullDetailsInquiryCard({super.key, 
    required this.l10n,
    required this.showInquiry,
    required this.hostContext,
  });

  final AppLocalizations l10n;
  final Future<void> Function(BuildContext, AppLocalizations) showInquiry;
  final BuildContext hostContext;

  @override
  Widget build(BuildContext context) {
    return adFullDetailsWhiteCard(
      child: Row(
        children: [
          MotionIcon(Icons.chat_outlined, color: AppColors.ink),
          const SizedBox(width: 9),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  l10n.productSellerInquiryTitle,
                  style: TextStyle(
                    color: AppColors.ink,
                    fontWeight: FontWeight.bold,
                    fontSize: 13,
                  ),
                ),
                Text(
                  l10n.productSellerInquiryHint,
                  style: TextStyle(
                    color: AppColors.textSecondary,
                    fontSize: 10,
                  ),
                ),
              ],
            ),
          ),
          OutlinedButton.icon(
            onPressed: () => showInquiry(hostContext, l10n),
            icon: const MotionIcon(Icons.send_outlined, size: 14),
            label: Text(l10n.productSendInquiry),
            style: OutlinedButton.styleFrom(
              foregroundColor: AppColors.ink,
              backgroundColor: AppColors.surfaceHighlight,
              side: BorderSide.none,
              padding: const EdgeInsets.symmetric(horizontal: 10),
            ),
          ),
        ],
      ),
    );
  }
}

class AdFullDetailsAdInfoCard extends StatelessWidget {
  const AdFullDetailsAdInfoCard({super.key, 
    required this.product,
    required this.productValue,
  });

  final ProductReview product;
  final ProductReview productValue;

  @override
  Widget build(BuildContext context) {
    return adFullDetailsWhiteCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          AdFullDetailsSectionTitle(title: 'بيانات الإعلان', icon: Icons.info_outline, product: productValue),
          const SizedBox(height: 10),
          for (final entry in product.details)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 5),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  SizedBox(
                    width: 110,
                    child: Text(
                      entry.key,
                      style: TextStyle(
                        color: AppColors.textMuted,
                        fontSize: 12,
                      ),
                    ),
                  ),
                  Expanded(
                    child: Text(
                      entry.value,
                      style: TextStyle(
                        color: AppColors.ink,
                        fontSize: 13,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                ],
              ),
            ),
        ],
      ),
    );
  }
}

class AdFullDetailsSectionTitle extends StatelessWidget {
  const AdFullDetailsSectionTitle({super.key, 
    required this.title,
    required this.icon,
    required this.product,
  });

  final String title;
  final IconData icon;
  final ProductReview product;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        MotionIcon(icon, color: AppColors.info, size: 20),
        const SizedBox(width: 7),
        Expanded(
          child: Text(
            title,
            style: TextStyle(
              color: AppColors.ink,
              fontSize: 13,
              fontWeight: FontWeight.w600,
            ),
          ),
        ),
        CountText(
          '${product.photoCount} ${AppLocalizations.of(context)!.productPhotoCount}',
          style: TextStyle(color: AppColors.textSecondary, fontSize: 9),
        ),
      ],
    );
  }
}

Widget adFullDetailsFeaturedBadge(String label) {
  return Container(
    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
    decoration: BoxDecoration(
      color: AppColors.warningBorder,
      borderRadius: BorderRadius.circular(20),
    ),
    child: Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        MotionIcon(Icons.star, size: 14, color: AppColors.warningDark),
        const SizedBox(width: 4),
        Text(
          label,
          style: TextStyle(
            color: AppColors.warningDark,
            fontSize: 10,
            fontWeight: FontWeight.w700,
          ),
        ),
      ],
    ),
  );
}

Widget adFullDetailsFieldLabel(String label, {bool required = false}) {
  return Text.rich(
    TextSpan(
      children: [
        if (required)
          TextSpan(
            text: '* ',
            style: TextStyle(color: AppColors.danger, fontSize: 13),
          ),
        TextSpan(text: label),
      ],
    ),
    style: TextStyle(
      color: AppColors.ink,
      fontSize: 12,
      fontWeight: FontWeight.w600,
    ),
  );
}

InputDecoration adFullDetailsInputDecoration({
  Widget? suffix,
  String? hint,
  String? counterText,
}) {
  return InputDecoration(
    hintText: hint,
    suffix: suffix,
    counterText: counterText,
    filled: true,
    fillColor: AppColors.surfaceLight,
    contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
    border: OutlineInputBorder(
      borderRadius: BorderRadius.circular(12),
      borderSide: BorderSide.none,
    ),
  );
}

Widget adFullDetailsAdHistoryCard(AppLocalizations l10n) {
  final entries = [
    (l10n.productHistoryCreated, '10:30', Icons.check_circle),
    (l10n.productHistoryDocumentsAttached, '10:32', Icons.attach_file),
    (l10n.productHistoryAssigned, '10:45', Icons.assignment_outlined),
    (l10n.productHistoryCurrent, '', Icons.radio_button_checked),
  ];
  return adFullDetailsWhiteCard(
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            MotionIcon(Icons.history, color: AppColors.info, size: 19),
            const SizedBox(width: 7),
            Text(
              l10n.productAdHistoryTitle,
              style: TextStyle(
                color: AppColors.ink,
                fontWeight: FontWeight.bold,
                fontSize: 14,
              ),
            ),
            const Spacer(),
            adFullDetailsSmallStatus(l10n.productHistoryOpenStatus),
          ],
        ),
        const SizedBox(height: 12),
        for (var i = 0; i < entries.length; i++)
          adFullDetailsHistoryEntry(
            title: entries[i].$1,
            time: entries[i].$2,
            icon: entries[i].$3,
            isLast: i == entries.length - 1,
          ),
      ],
    ),
  );
}

Widget adFullDetailsHistoryEntry({
  required String title,
  required String time,
  required IconData icon,
  required bool isLast,
}) {
  return IntrinsicHeight(
    child: Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        SizedBox(
          width: 24,
          child: Column(
            children: [
              MotionIcon(
                icon,
                size: 19,
                color: isLast ? AppColors.info : AppColors.ink,
              ),
              if (!isLast)
                Expanded(
                  child: Container(
                    width: 1.5,
                    color: AppColors.cardBorder,
                  ),
                ),
            ],
          ),
        ),
        const SizedBox(width: 7),
        Expanded(
          child: Padding(
            padding: const EdgeInsets.only(bottom: 14),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: TextStyle(
                    color: isLast ? AppColors.ink : AppColors.info,
                    fontSize: 10,
                    fontWeight: isLast ? FontWeight.bold : FontWeight.normal,
                  ),
                ),
                if (time.isNotEmpty)
                  Text(
                    time,
                    style: TextStyle(
                      color: AppColors.textSecondary,
                      fontSize: 9,
                    ),
                  ),
              ],
            ),
          ),
        ),
      ],
    ),
  );
}

Widget adFullDetailsPermissionNotice(AppLocalizations l10n) {
  return Container(
    padding: const EdgeInsets.all(12),
    decoration: BoxDecoration(
      color: AppColors.surfaceLight,
      borderRadius: BorderRadius.circular(14),
    ),
    child: Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        MotionIcon(Icons.security_outlined, color: AppColors.info, size: 19),
        const SizedBox(width: 8),
        Expanded(
          child: Text(
            l10n.productEditPermissionHint,
            style: TextStyle(
              color: AppColors.textSecondary,
              fontSize: 9,
              height: 1.4,
            ),
          ),
        ),
      ],
    ),
  );
}

Widget adFullDetailsFinalDecisionNotice(AppLocalizations l10n) {
  return Padding(
    padding: const EdgeInsets.symmetric(horizontal: 4),
    child: Row(
      children: [
        MotionIcon(Icons.verified_user_outlined,
            color: AppColors.info, size: 18),
        const SizedBox(width: 7),
        Expanded(
          child: Text(
            l10n.productFinalDecisionLabel,
            style: TextStyle(
              color: AppColors.textSecondary,
              fontSize: 10,
            ),
          ),
        ),
      ],
    ),
  );
}

Widget adFullDetailsWhiteCard({required Widget child}) {
  return Container(
    padding: const EdgeInsets.all(14),
    decoration: BoxDecoration(
      color: AppColors.surface,
      borderRadius: BorderRadius.circular(17),
    ),
    child: child,
  );
}

Widget adFullDetailsSmallStatus(String label) {
  return Container(
    padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 4),
    decoration: BoxDecoration(
      color: AppColors.surfaceLight,
      borderRadius: BorderRadius.circular(8),
    ),
    child: Text(
      label,
      style: TextStyle(
        color: AppColors.textSecondary,
        fontSize: 8,
      ),
    ),
  );
}

String adFullDetailsDigitsForLocale(String value, bool isArabic) {
  const arabicDigits = '٠١٢٣٤٥٦٧٨٩';
  const latinDigits = '0123456789';
  final buffer = StringBuffer();
  for (final rune in value.runes) {
    final char = String.fromCharCode(rune);
    final index = arabicDigits.indexOf(char);
    if (index >= 0) {
      buffer.write(latinDigits[index]);
    } else if (char.codeUnitAt(0) >= 48 && char.codeUnitAt(0) <= 57) {
      buffer.write(char);
    } else if (char == '.' || char == ',') {
      buffer.write(char);
    }
  }
  final normalized = buffer.toString();
  if (isArabic) {
    return normalized.replaceAll('.', '');
  }
  return normalized;
}

String adFullDetailsCategoryName(ProductCategory category, AppLocalizations l10n) =>
    switch (category) {
      ProductCategory.homeAppliances => l10n.productCategoryHome,
      ProductCategory.electronics => l10n.productCategoryElectronics,
      ProductCategory.perfumesAndWatches => l10n.productCategoryWatches,
    };

String adFullDetailsConditionName(ProductCondition condition, AppLocalizations l10n) =>
    switch (condition) {
      ProductCondition.newInBox => l10n.productConditionNew,
      ProductCondition.used => l10n.productConditionUsed,
    };

IconData adFullDetailsIcon(ProductImageKind kind) => switch (kind) {
      ProductImageKind.watch => Icons.watch_outlined,
      ProductImageKind.appliance => Icons.kitchen_outlined,
      ProductImageKind.camera => Icons.camera_alt_outlined,
      ProductImageKind.phone => Icons.phone_iphone,
      ProductImageKind.fragrance => Icons.spa_outlined,
      ProductImageKind.tool => Icons.handyman_outlined,
    };
