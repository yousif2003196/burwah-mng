import 'package:flutter/material.dart';
import 'package:barwah_app/core/widgets/motion.dart';
import 'package:barwah_app/features/products/domain/entities/product_report.dart';
import 'package:barwah_app/core/theme/app_colors.dart';
import 'package:barwah_app/l10n/app_localizations.dart';
import 'package:barwah_app/core/widgets/motion_icon.dart';
import 'package:barwah_app/features/products/presentation/widgets/supervisor_profile/supervisor_profile_parts.dart';

class SupervisorProfileMetrics extends StatelessWidget {
  const SupervisorProfileMetrics({super.key, 
    required this.l10n,
    required this.isWasalny,
    required this.usedOverview,
    required this.reportLoading,
    required this.loadUsedOverview,
    required this.reportFailed,
    required this.report,
    required this.loadReport,
    required this.hostContext,
  });

  final AppLocalizations l10n;
  final bool isWasalny;
  final Map<String, dynamic>? usedOverview;
  final bool reportLoading;
  final Future<void> Function() loadUsedOverview;
  final bool reportFailed;
  final ProductReport? report;
  final Future<void> Function() loadReport;
  final BuildContext hostContext;

  @override
  Widget build(BuildContext context) {
    if (supervisorProfileRemote && isWasalny) return SupervisorProfileUsedMetrics(usedOverview: usedOverview, reportLoading: reportLoading, loadUsedOverview: loadUsedOverview, reportFailed: reportFailed, hostContext: hostContext);
    if (supervisorProfileRemote) {
      if (reportLoading && report == null) {
        return const Padding(
          padding: EdgeInsets.all(24),
          child: Center(child: CircularProgressIndicator()),
        );
      }
      final r = report;
      if (r == null) {
        return TextButton.icon(
          onPressed: loadReport,
          icon: const MotionIcon(Icons.refresh),
          label: Text(reportFailed
              ? 'تعذر تحميل المؤشرات، اضغط للمحاولة'
              : 'تحميل المؤشرات'),
        );
      }
      final real = [
        SupervisorProfileProfileMetric(
          title: 'إعلانات تمت مراجعتها',
          value: '${r.reviewed}',
          detail: 'آخر 30 يومًا',
          icon: Icons.verified_outlined,
          color: AppColors.info,
        ),
        SupervisorProfileProfileMetric(
          title: 'نسبة القبول',
          value: '${r.approvalRate.toStringAsFixed(1)}%',
          detail: '${r.approved} معتمد من ${r.reviewed}',
          icon: Icons.handshake_outlined,
          color: AppColors.info,
        ),
        SupervisorProfileProfileMetric(
          title: 'إعلانات مرفوضة',
          value: '${r.declined}',
          detail: 'آخر 30 يومًا',
          icon: Icons.block_outlined,
          color: AppColors.infoDark,
        ),
        SupervisorProfileProfileMetric(
          title: 'متوسط وقت المراجعة',
          value: supervisorProfileAverageValue(r.myAverageMinutes),
          unit: supervisorProfileAverageUnit(r.myAverageMinutes),
          detail: r.myAverageMinutes == null
              ? 'بيتحسب من فتحك للإعلان لحد قرارك'
              : 'من فتحك للإعلان لحد قرارك (${r.myMeasuredDecisions} قرار)',
          icon: Icons.bolt,
          color: AppColors.info,
        ),
        SupervisorProfileProfileMetric(
          title: 'بانتظار المراجعة الآن',
          value: '${r.pending}',
          detail: 'إعلانات جديدة في الطابور',
          icon: Icons.hourglass_bottom_outlined,
          color: AppColors.infoDark,
        ),
      ];
      return LayoutBuilder(
        builder: (hostContext, constraints) {
          const gap = 10.0;
          final width = (constraints.maxWidth - gap) / 2;
          return Wrap(
            spacing: gap,
            runSpacing: gap,
            children: [
              for (final m in real)
                SizedBox(width: width, height: 118, child: supervisorProfileMetricCard(m)),
            ],
          );
        },
      );
    }
    final metrics = [
      SupervisorProfileProfileMetric(
        title: l10n.productProfileReviewed,
        value: '248',
        detail: l10n.productProfileSinceLastMonth,
        icon: Icons.verified_outlined,
        color: AppColors.info,
      ),
      SupervisorProfileProfileMetric(
        title: l10n.productProfileApprovalMetric,
        value: '94.6%',
        detail: l10n.productProfileApprovedOfTotal,
        icon: Icons.handshake_outlined,
        color: AppColors.info,
      ),
      SupervisorProfileProfileMetric(
        title: l10n.productProfileResponseSpeed,
        value: '3.8',
        unit: l10n.productReportMinuteUnit,
        detail: l10n.productProfileFasterThanAverage,
        icon: Icons.bolt,
        color: AppColors.infoDark,
      ),
      SupervisorProfileProfileMetric(
        title: l10n.productProfileQualityMetric,
        value: '4.9',
        detail: l10n.productProfileQualityDetail,
        icon: Icons.star,
        color: AppColors.infoDark,
      ),
    ];

    return LayoutBuilder(
      builder: (hostContext, constraints) {
        const gap = 10.0;
        final width = (constraints.maxWidth - gap) / 2;
        return Wrap(
          spacing: gap,
          runSpacing: gap,
          children: metrics
              .map(
                (metric) => SizedBox(
                  width: width,
                  height: 118,
                  child: supervisorProfileMetricCard(metric),
                ),
              )
              .toList(),
        );
      },
    );
  }
}

class SupervisorProfileUsedMetrics extends StatelessWidget {
  const SupervisorProfileUsedMetrics({super.key, 
    required this.usedOverview,
    required this.reportLoading,
    required this.loadUsedOverview,
    required this.reportFailed,
    required this.hostContext,
  });

  final Map<String, dynamic>? usedOverview;
  final bool reportLoading;
  final Future<void> Function() loadUsedOverview;
  final bool reportFailed;
  final BuildContext hostContext;

  @override
  Widget build(BuildContext context) {
    final o = usedOverview;
    if (o == null) {
      if (reportLoading) {
        return const Padding(
          padding: EdgeInsets.all(24),
          child: Center(child: CircularProgressIndicator()),
        );
      }
      return TextButton.icon(
        onPressed: loadUsedOverview,
        icon: const MotionIcon(Icons.refresh),
        label: Text(reportFailed
            ? 'تعذر تحميل المؤشرات، اضغط للمحاولة'
            : 'تحميل المؤشرات'),
      );
    }
    int n(String k) => (o[k] as num?)?.toInt() ?? 0;
    final avg = (o['averageMinutes'] as num?)?.toDouble();
    final rate = (o['approvalRate'] as num?)?.toDouble() ?? 0;
    final real = [
      SupervisorProfileProfileMetric(
        title: 'إعلانات تمت مراجعتها',
        value: '${n('reviewedLast30')}',
        detail: 'آخر 30 يومًا • الإجمالي ${n('reviewedTotal')}',
        icon: Icons.verified_outlined,
        color: AppColors.info,
      ),
      SupervisorProfileProfileMetric(
        title: 'نسبة القبول',
        value: '${rate.toStringAsFixed(1)}%',
        detail: '${n('approved')} معتمد • ${n('rejected')} مرفوض',
        icon: Icons.handshake_outlined,
        color: AppColors.info,
      ),
      SupervisorProfileProfileMetric(
        title: 'طلبات وصلني',
        value: '${n('requestsDecided')}',
        detail: 'قيد المراجعة الآن: ${n('pendingRequests')}',
        icon: Icons.local_shipping_outlined,
        color: AppColors.infoDark,
      ),
      SupervisorProfileProfileMetric(
        title: 'متوسط وقت المراجعة',
        value: supervisorProfileAverageValue(avg),
        unit: supervisorProfileAverageUnit(avg),
        detail: avg == null
            ? 'بيتحسب من فتحك للعنصر لحد قرارك'
            : 'من فتحك للعنصر لحد قرارك (${n('measuredDecisions')} قرار)',
        icon: Icons.bolt,
        color: AppColors.info,
      ),
      SupervisorProfileProfileMetric(
        title: 'بانتظار المراجعة الآن',
        value: '${n('pending')}',
        detail: 'إعلانات مستعملة في الطابور',
        icon: Icons.hourglass_bottom_outlined,
        color: AppColors.infoDark,
      ),
    ];
    return LayoutBuilder(
      builder: (hostContext, constraints) {
        const gap = 10.0;
        final width = (constraints.maxWidth - gap) / 2;
        return Wrap(
          spacing: gap,
          runSpacing: gap,
          children: [
            for (final m in real)
              SizedBox(width: width, height: 118, child: supervisorProfileMetricCard(m)),
          ],
        );
      },
    );
  }
}

Widget supervisorProfileMetricCard(SupervisorProfileProfileMetric metric) {
  return Container(
    padding: const EdgeInsets.all(12),
    decoration: supervisorProfileCardDecoration(),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Container(
              width: 30,
              height: 30,
              decoration: BoxDecoration(
                color: AppColors.surfaceLight,
                borderRadius: BorderRadius.circular(9),
              ),
              child: MotionIcon(metric.icon, size: 17, color: metric.color),
            ),
            const SizedBox(width: 7),
            Expanded(
              child: Text(
                metric.title,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  color: AppColors.textSecondary,
                  fontSize: 10,
                ),
              ),
            ),
          ],
        ),
        const Spacer(),
        Align(
          alignment: AlignmentDirectional.centerEnd,
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              CountText(
                metric.value,
                style: TextStyle(
                  color: AppColors.ink,
                  fontSize: 20,
                  fontWeight: FontWeight.w800,
                ),
              ),
              if (metric.unit != null) ...[
                const SizedBox(width: 4),
                Text(
                  metric.unit!,
                  style: TextStyle(
                    color: AppColors.textSecondary,
                    fontSize: 9,
                  ),
                ),
              ],
            ],
          ),
        ),
        const SizedBox(height: 3),
        Text(
          metric.detail,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: TextStyle(color: metric.color, fontSize: 9),
        ),
      ],
    ),
  );
}

String supervisorProfileAverageValue(double? minutes) {
  if (minutes == null) return '—';
  if (minutes >= 1440) return (minutes / 1440).toStringAsFixed(1);
  if (minutes >= 60) return (minutes / 60).toStringAsFixed(1);
  return minutes.round().toString();
}

String? supervisorProfileAverageUnit(double? minutes) {
  if (minutes == null) return null;
  if (minutes >= 1440) return 'يوم';
  if (minutes >= 60) return 'ساعة';
  return 'دقيقة';
}

class SupervisorProfileProfileMetric {
  final String title;
  final String value;
  final String detail;
  final IconData icon;
  final Color color;
  final String? unit;

  const SupervisorProfileProfileMetric({
    required this.title,
    required this.value,
    required this.detail,
    required this.icon,
    required this.color,
    this.unit,
  });
}
