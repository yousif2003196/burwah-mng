import 'package:flutter/material.dart';
import 'package:barwah_app/core/theme/app_colors.dart';
import 'package:barwah_app/core/widgets/motion_icon.dart';
import 'package:barwah_app/features/products/domain/entities/product_report.dart';
import 'package:barwah_app/l10n/app_localizations.dart';
import 'package:barwah_app/features/products/presentation/widgets/product_reports/product_reports_sections.dart';

class ProductReportsMetrics extends StatelessWidget {
  const ProductReportsMetrics({super.key, 
    required this.report,
    required this.l10n,
    required this.isArabic,
  });

  final ProductReport report;
  final AppLocalizations l10n;
  final bool isArabic;

  @override
  Widget build(BuildContext context) {
    final change = report.changePercent;
    final changeText = change == null
        ? '—'
        : '${change > 0 ? '+' : ''}${change.round()}%';
    final avg = productReportsAverageText(report.averageMinutes, l10n);
    final cards = [
      ProductReportsMetricCardData(
        title: l10n.productReportReviewedAds,
        value: report.reviewed.toString(),
        detail: '$changeText ${l10n.productReportComparedToPrevious}',
        icon: Icons.shield_outlined,
        iconColor: AppColors.info,
      ),
      ProductReportsMetricCardData(
        title: l10n.productReportApprovalRate,
        value: '${report.approvalRate.round()}%',
        detail: l10n.productReportApprovedCount(report.approved),
        icon: Icons.check_circle,
        iconColor: AppColors.infoDark,
      ),
      ProductReportsMetricCardData(
        title: l10n.productReportDeclinedRate,
        value: '${report.rejectionRate.round()}%',
        detail: l10n.productReportDeclinedCount(report.declined),
        icon: Icons.block_outlined,
        iconColor: AppColors.danger,
        isDanger: true,
      ),
      ProductReportsMetricCardData(
        title: l10n.productReportAverageReview,
        value: avg.$1,
        detail: report.averageMinutes == null
            ? (isArabic ? 'لا توجد قرارات بعد' : 'No decisions yet')
            : (isArabic
                ? 'من الإرسال حتى القرار'
                : 'From submission to decision'),
        icon: Icons.timer_outlined,
        iconColor: AppColors.ink,
        unit: avg.$2,
      ),
    ];

    return LayoutBuilder(
      builder: (context, constraints) {
        const gap = 12.0;
        final width = (constraints.maxWidth - gap) / 2;
        return Wrap(
          spacing: gap,
          runSpacing: gap,
          children: cards
              .map((card) => SizedBox(
                    width: width,
                    height: 128,
                    child: productReportsMetricCard(card),
                  ))
              .toList(),
        );
      },
    );
  }
}

/// Average review time in a suitable unit (minute / hour / day).
(String, String?) productReportsAverageText(double? minutes, AppLocalizations l10n) {
  if (minutes == null) return ('—', null);
  final isArabic = l10n.localeName.startsWith('ar');
  if (minutes >= 1440) {
    return ((minutes / 1440).toStringAsFixed(1), isArabic ? 'يوم' : 'd');
  }
  if (minutes >= 60) {
    return ((minutes / 60).toStringAsFixed(1), isArabic ? 'ساعة' : 'h');
  }
  return (minutes.round().toString(), l10n.productReportMinuteUnit);
}

Widget productReportsMetricCard(ProductReportsMetricCardData data) {
  return Container(
    padding: const EdgeInsets.all(14),
    decoration: productReportsCardDecoration(),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Container(
              width: 34,
              height: 34,
              decoration: BoxDecoration(
                color: data.isDanger
                    ? AppColors.dangerLight
                    : AppColors.surfaceLight,
                borderRadius: BorderRadius.circular(10),
              ),
              child: MotionIcon(data.icon, size: 18, color: data.iconColor),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: Text(
                data.title,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  color: AppColors.textSecondary,
                  fontSize: 10,
                  fontWeight: FontWeight.w500,
                ),
              ),
            ),
          ],
        ),
        const Spacer(),
        Align(
          alignment: AlignmentDirectional.centerEnd,
          child: RichText(
            text: TextSpan(
              style: TextStyle(
                color: data.isDanger ? AppColors.danger : AppColors.ink,
                fontSize: 21,
                fontWeight: FontWeight.w800,
              ),
              children: [
                TextSpan(text: data.value),
                if (data.unit != null)
                  TextSpan(
                    text: ' ${data.unit}',
                    style: const TextStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 4),
        Text(
          data.detail,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: TextStyle(
            color: AppColors.info,
            fontSize: 9,
            fontWeight: FontWeight.w500,
          ),
        ),
      ],
    ),
  );
}

class ProductReportsMetricCardData {
  final String title;
  final String value;
  final String detail;
  final IconData icon;
  final Color iconColor;
  final bool isDanger;
  final String? unit;

  const ProductReportsMetricCardData({
    required this.title,
    required this.value,
    required this.detail,
    required this.icon,
    required this.iconColor,
    this.isDanger = false,
    this.unit,
  });
}
