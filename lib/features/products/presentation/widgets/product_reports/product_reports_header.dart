import 'package:flutter/material.dart';
import 'package:barwah_app/core/theme/app_colors.dart';
import 'package:barwah_app/core/widgets/motion_icon.dart';
import 'package:barwah_app/features/products/domain/entities/product_report.dart';
import 'package:barwah_app/l10n/app_localizations.dart';

enum ProductReportsReportPeriod { today, week, month, all, custom }

class ProductReportsReportHeading extends StatelessWidget {
  const ProductReportsReportHeading({super.key, 
    required this.l10n,
    required this.report,
    required this.isArabic,
    required this.showExportDialog,
  });

  final AppLocalizations l10n;
  final ProductReport report;
  final bool isArabic;
  final Future<void> Function(AppLocalizations, ProductReport, bool) showExportDialog;

  @override
  Widget build(BuildContext context) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.center,
      children: [
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  MotionIcon(Icons.analytics_outlined,
                      size: 15, color: AppColors.info),
                  const SizedBox(width: 5),
                  Expanded(
                    child: Text(
                      l10n.productReportEyebrow,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        color: AppColors.info,
                        fontSize: 10,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 5),
              Text(
                l10n.productReportTitle,
                style: TextStyle(
                  color: AppColors.ink,
                  fontSize: 18,
                  fontWeight: FontWeight.w800,
                ),
              ),
            ],
          ),
        ),
        const SizedBox(width: 8),
        OutlinedButton.icon(
          onPressed: () => showExportDialog(l10n, report, isArabic),
          icon: const MotionIcon(Icons.file_download_outlined, size: 17),
          label: Text(l10n.productReportExport),
          style: OutlinedButton.styleFrom(
            foregroundColor: AppColors.ink,
            backgroundColor: AppColors.surface,
            side: BorderSide.none,
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(13),
            ),
            textStyle:
                const TextStyle(fontSize: 11, fontWeight: FontWeight.w700),
          ),
        ),
      ],
    );
  }
}

class ProductReportsPeriodSelector extends StatelessWidget {
  const ProductReportsPeriodSelector({super.key, 
    required this.l10n,
    required this.isArabic,
    required this.period,
    required this.customRange,
    required this.selectPeriod,
  });

  final AppLocalizations l10n;
  final bool isArabic;
  final ProductReportsReportPeriod period;
  final DateTimeRange? customRange;
  final Future<void> Function(ProductReportsReportPeriod) selectPeriod;

  @override
  Widget build(BuildContext context) {
    final periods = [
      (ProductReportsReportPeriod.today, l10n.productReportToday),
      (ProductReportsReportPeriod.week, l10n.productReportThisWeek),
      (ProductReportsReportPeriod.month, l10n.productReportThisMonth),
      (ProductReportsReportPeriod.all, isArabic ? 'الكل' : 'All time'),
      (ProductReportsReportPeriod.custom, l10n.productReportCustom),
    ];

    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      child: Row(
        children: periods.map((entry) {
          final selected = period == entry.$1;
          final label = entry.$1 == ProductReportsReportPeriod.custom && customRange != null
              ? productReportsFormatDateRange(customRange!)
              : entry.$2;
          return Padding(
            padding: const EdgeInsetsDirectional.only(end: 7),
            child: ChoiceChip(
              selected: selected,
              showCheckmark: false,
              avatar: selected
                  ? MotionIcon(Icons.circle, size: 7, color: AppColors.info)
                  : entry.$1 == ProductReportsReportPeriod.custom
                      ? const MotionIcon(Icons.calendar_month_outlined,
                          size: 15)
                      : null,
              label: Text(label),
              onSelected: (_) => selectPeriod(entry.$1),
              backgroundColor: AppColors.surface,
              selectedColor: AppColors.primaryDark,
              labelStyle: TextStyle(
                color: selected ? Colors.white : AppColors.textSecondary,
                fontSize: 11,
                fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
              ),
              side: BorderSide.none,
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 1),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(24),
              ),
            ),
          );
        }).toList(),
      ),
    );
  }
}

class ProductReportsErrorBanner extends StatelessWidget {
  const ProductReportsErrorBanner({super.key, 
    required this.isArabic,
    required this.loadReport,
  });

  final bool isArabic;
  final Future<void> Function() loadReport;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      decoration: BoxDecoration(
        color: AppColors.dangerLight,
        borderRadius: BorderRadius.circular(12),
      ),
      child: Row(
        children: [
          MotionIcon(Icons.error_outline, size: 17, color: AppColors.danger),
          const SizedBox(width: 7),
          Expanded(
            child: Text(
              isArabic
                  ? 'تعذر تحميل التقرير. الأرقام المعروضة قد تكون قديمة.'
                  : 'Could not load the report. Figures shown may be stale.',
              style: TextStyle(color: AppColors.dangerDark, fontSize: 11),
            ),
          ),
          TextButton(
            onPressed: loadReport,
            child: Text(isArabic ? 'إعادة المحاولة' : 'Retry',
                style: const TextStyle(fontSize: 11)),
          ),
        ],
      ),
    );
  }
}

String productReportsFormatDateRange(DateTimeRange range) {
  String format(DateTime date) =>
      '${date.day.toString().padLeft(2, '0')}/${date.month.toString().padLeft(2, '0')}';
  return '${format(range.start)} - ${format(range.end)}';
}

String productReportsEscapeCsv(String value) => '"${value.replaceAll('"', '""')}"';
