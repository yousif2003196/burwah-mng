import 'package:flutter/material.dart';
import 'package:barwah_app/core/widgets/motion.dart';
import 'package:barwah_app/core/theme/app_colors.dart';
import 'package:barwah_app/features/merchants/domain/entities/merchant_entity.dart';
import 'package:barwah_app/features/merchants/presentation/screens/merchant_details_screen.dart';
import 'package:barwah_app/l10n/app_localizations.dart';
import 'package:barwah_app/core/widgets/motion_icon.dart';

class SupervisedMerchantsMerchantCard extends StatelessWidget {
  const SupervisedMerchantsMerchantCard({super.key, 
    required this.merchant,
    required this.l10n,
    required this.isSuspended,
    required this.suspensionOverrides,
    required this.hostContext,
  });

  final MerchantEntity merchant;
  final AppLocalizations l10n;
  final bool isSuspended;
  final Map<String, bool> suspensionOverrides;
  final BuildContext hostContext;

  @override
  Widget build(BuildContext context) {
    final isArabic = Localizations.localeOf(hostContext).languageCode == 'ar';
    final hasFinancialAlert = merchant.financialWithdrawalAlert != null;
    final hasSupervisoryNote = merchant.violationNotice != null && !isSuspended;

    return Container(
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color:
              isSuspended ? AppColors.danger : AppColors.cardBorder,
        ),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.03),
            blurRadius: 8,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                decoration: BoxDecoration(
                  color: AppColors.surfaceLight,
                  borderRadius: BorderRadius.circular(6),
                ),
                child: Text(
                  merchant.getCode(),
                  style: TextStyle(
                    color: AppColors.infoDark,
                    fontSize: 11.5,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ),
              const SizedBox(width: 8),
              Flexible(
                child: supervisedMerchantsStatusPill(merchant, isSuspended,
                    hasFinancialAlert, hasSupervisoryNote, l10n),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Text(
            merchant.getName(isArabic),
            style: TextStyle(
              color: AppColors.ink,
              fontSize: 15.5,
              fontWeight: FontWeight.bold,
            ),
          ),
          const SizedBox(height: 6),
          Align(
            alignment: AlignmentDirectional.centerStart,
            child: supervisedMerchantsMerchantTierBadge(l10n, merchant.isFeatured),
          ),
          const SizedBox(height: 4),
          Text(
            '${merchant.getLocation(isArabic)} • ${merchant.getDelegateName(isArabic)}',
            style: TextStyle(
              color: AppColors.textSecondary,
              fontSize: 12,
            ),
          ),
          if (hasFinancialAlert) ...[
            const SizedBox(height: 12),
            Container(
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                color: AppColors.warningLight,
                borderRadius: BorderRadius.circular(10),
                border: Border.all(color: AppColors.warningBorder),
              ),
              child: Row(
                children: [
                  MotionIcon(
                    Icons.warning_amber_rounded,
                    color: AppColors.warning,
                    size: 18,
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      merchant.financialWithdrawalAlert!,
                      style: TextStyle(
                        color: AppColors.warningDark,
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],
          if (hasSupervisoryNote) ...[
            const SizedBox(height: 12),
            Container(
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                color: AppColors.infoLight,
                borderRadius: BorderRadius.circular(10),
                border: Border.all(color: AppColors.infoBorder),
              ),
              child: Row(
                children: [
                  MotionIcon(
                    Icons.info_outline,
                    color: AppColors.info,
                    size: 18,
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      merchant.violationNotice!,
                      style: TextStyle(
                        color: AppColors.info,
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],
          if (isSuspended && merchant.violationNotice != null) ...[
            const SizedBox(height: 12),
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: AppColors.dangerLight,
                borderRadius: BorderRadius.circular(10),
                border: Border.all(color: AppColors.dangerBorder),
              ),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  MotionIcon(
                    Icons.report_problem_outlined,
                    color: AppColors.danger,
                    size: 20,
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          l10n.descriptionStandardsViolation,
                          style: TextStyle(
                            color: AppColors.dangerDark,
                            fontSize: 13,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          l10n.zeroAdsDisplayedSuspended,
                          style: TextStyle(
                            color: AppColors.danger,
                            fontSize: 11.5,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ],
          const SizedBox(height: 14),
          Row(
            children: [
              Expanded(
                child: supervisedMerchantsMetricTile(
                  value: '${merchant.activeAdsCount ?? merchant.adsCount}',
                  label: l10n.activeAdsHeader,
                  valueColor: isSuspended
                      ? AppColors.textMuted
                      : AppColors.textPrimary,
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: supervisedMerchantsMetricTile(
                  value: '${merchant.pendingReviewCount ?? 0}',
                  label: l10n.pendingReviewHeader,
                  valueColor: (merchant.pendingReviewCount ?? 0) > 0
                      ? AppColors.warning
                      : AppColors.textPrimary,
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: supervisedMerchantsMetricTile(
                  value: isSuspended
                      ? l10n.suspendedBadge
                      : merchant.commissionType == 'fixed'
                          ? '${supervisedMerchantsTrim(merchant.commissionFixedAmount ?? 0)} ج.م'
                          : '${supervisedMerchantsTrim(merchant.commissionPercent ?? merchant.defaultCommissionPercent ?? 0)}%',
                  label: isSuspended
                      ? 'الحالة: موقوف'
                      : merchant.commissionType == 'default'
                          ? 'العمولة العامة'
                          : 'عمولة التاجر',
                  valueColor: isSuspended
                      ? AppColors.danger
                      : AppColors.textPrimary,
                ),
              ),
            ],
          ),
          const SizedBox(height: 16),
          SizedBox(
            width: double.infinity,
            child: ElevatedButton(
              onPressed: () {
                Navigator.of(hostContext).push(
                  MaterialPageRoute<void>(
                    builder: (_) => MerchantDetailsScreen(
                      merchant: merchant,
                      isLocallySuspended: suspensionOverrides[merchant.id],
                    ),
                  ),
                );
              },
              style: ElevatedButton.styleFrom(
                backgroundColor: AppColors.primaryDark,
                foregroundColor: Colors.white,
                padding: const EdgeInsets.symmetric(vertical: 11),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(10),
                ),
                elevation: 0,
              ),
              child: Text(
                isArabic ? 'سجل التاجر' : 'Merchant record',
                style: const TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.bold,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

Widget supervisedMerchantsMerchantTierBadge(AppLocalizations l10n, bool isFeatured) {
  final color =
      isFeatured ? AppColors.warningDark : AppColors.textSecondary;
  return Container(
    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
    decoration: BoxDecoration(
      color: isFeatured ? AppColors.warningBorder : AppColors.surfaceLight,
      borderRadius: BorderRadius.circular(16),
    ),
    child: Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        MotionIcon(
          isFeatured ? Icons.star : Icons.storefront_outlined,
          size: 12,
          color: color,
        ),
        const SizedBox(width: 4),
        Text(
          isFeatured
              ? l10n.merchantFeaturedBadge
              : l10n.merchantStandardBadge,
          style: TextStyle(
            color: color,
            fontSize: 10,
            fontWeight: FontWeight.w600,
          ),
        ),
      ],
    ),
  );
}

Widget supervisedMerchantsStatusPill(MerchantEntity merchant, bool isSuspended,
    bool hasFinancialAlert, bool hasSupervisoryNote, AppLocalizations l10n) {
  Color bg;
  Color border;
  Color text;
  String label;

  if (isSuspended) {
    bg = AppColors.dangerLight;
    border = AppColors.dangerBorder;
    text = AppColors.danger;
    label = l10n.temporarySuspendedMetric;
  } else if (hasFinancialAlert) {
    bg = AppColors.warningLight;
    border = AppColors.warningBorder;
    text = AppColors.warning;
    label = 'تنبيه مالي';
  } else if (hasSupervisoryNote) {
    bg = AppColors.infoLight;
    border = AppColors.infoBorder;
    text = AppColors.info;
    label = 'ملاحظة إشرافية';
  } else {
    bg = AppColors.successLight;
    border = AppColors.successBorder;
    text = AppColors.success;
    label = l10n.activeAndVerifiedMetric;
  }

  return Container(
    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
    decoration: BoxDecoration(
      color: bg,
      borderRadius: BorderRadius.circular(20),
      border: Border.all(color: border),
    ),
    child: Text(
      label,
      maxLines: 1,
      overflow: TextOverflow.ellipsis,
      style: TextStyle(
        color: text,
        fontSize: 11.5,
        fontWeight: FontWeight.bold,
      ),
    ),
  );
}

Widget supervisedMerchantsMetricTile({
  required String value,
  required String label,
  required Color valueColor,
}) {
  return Container(
    padding: const EdgeInsets.symmetric(vertical: 8, horizontal: 6),
    decoration: BoxDecoration(
      color: AppColors.background,
      borderRadius: BorderRadius.circular(8),
      border: Border.all(color: AppColors.surfaceLight),
    ),
    child: Column(
      children: [
        FittedBox(fit: BoxFit.scaleDown, alignment: AlignmentDirectional.centerStart, child: CountText(
          value,
          style: TextStyle(
            color: valueColor,
            fontSize: 13.5,
            fontWeight: FontWeight.bold,
          ),
          maxLines: 1,
 softWrap: false,
        )),
        const SizedBox(height: 2),
        Text(
          label,
          style: TextStyle(
            color: AppColors.textSecondary,
            fontSize: 10.5,
          ),
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
        ),
      ],
    ),
  );
}

String supervisedMerchantsTrim(double v) => v == v.truncateToDouble() ? v.toStringAsFixed(0) : v.toStringAsFixed(1);
