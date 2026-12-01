import 'package:flutter/material.dart';
import 'package:barwah_app/core/auth/auth_session.dart';
import 'package:barwah_app/core/di/injection_container.dart';
import 'package:barwah_app/core/network/api_consumer.dart';
import 'package:barwah_app/core/theme/app_colors.dart';
import 'package:barwah_app/core/widgets/motion.dart';
import 'package:barwah_app/core/widgets/motion_icon.dart';
import 'package:barwah_app/features/products/domain/entities/product_report.dart';
import 'package:barwah_app/features/products/presentation/screens/product_supervisor_audit_screen.dart';
import 'package:barwah_app/features/support/data/datasources/support_inbox_api_data_source.dart';
import 'package:barwah_app/l10n/app_localizations.dart';

/// New-products complaints from the tickets users raise.
class ProductReportsComplaintStats {
  final int open;
  final int overdue;
  final int closed;

  const ProductReportsComplaintStats({
    required this.open,
    required this.overdue,
    required this.closed,
  });
}

class ProductReportsComplaintsSection extends StatelessWidget {
  const ProductReportsComplaintsSection({super.key, 
    required this.isArabic,
    required this.complaintsFuture,
  });

  final bool isArabic;
  final Future<ProductReportsComplaintStats>? complaintsFuture;

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<ProductReportsComplaintStats>(
      future: complaintsFuture,
      builder: (context, snapshot) {
        final stats = snapshot.data;
        return productReportsSectionCard(
          title: isArabic
              ? 'شكاوى المنتجات الجديدة'
              : 'New-product complaints',
          icon: Icons.support_agent_outlined,
          child: snapshot.hasError
              ? Text(
                  isArabic
                      ? 'تعذر تحميل الشكاوى.'
                      : 'Could not load complaints.',
                  style: TextStyle(color: AppColors.textSecondary, fontSize: 12),
                )
              : stats == null
                  ? const Padding(
                      padding: EdgeInsets.all(8),
                      child: Center(
                        child: SizedBox(
                          width: 18,
                          height: 18,
                          child: CircularProgressIndicator(strokeWidth: 2),
                        ),
                      ),
                    )
                  : Column(
                      children: [
                        productReportsCountRow(
                            isArabic ? 'شكاوى مفتوحة' : 'Open complaints',
                            stats.open),
                        productReportsCountRow(
                            isArabic
                                ? 'شكاوى متأخرة (+24 ساعة)'
                                : 'Overdue complaints (24h+)',
                            stats.overdue,
                            alert: true),
                        productReportsCountRow(
                            isArabic ? 'شكاوى منتهية' : 'Closed complaints',
                            stats.closed),
                      ],
                    ),
        );
      },
    );
  }
}

class ProductReportsAuditSection extends StatelessWidget {
  const ProductReportsAuditSection({super.key, 
    required this.report,
    required this.l10n,
    required this.isArabic,
  });

  final ProductReport report;
  final AppLocalizations l10n;
  final bool isArabic;

  @override
  Widget build(BuildContext context) {
    return productReportsSectionCard(
      title: l10n.productReportAuditTitle,
      icon: Icons.history,
      trailing: TextButton(
        onPressed: () => Navigator.of(context).push(
          MaterialPageRoute<void>(
            builder: (_) => const ProductSupervisorAuditScreen(),
          ),
        ),
        style: TextButton.styleFrom(
          padding: const EdgeInsets.symmetric(horizontal: 4),
          minimumSize: Size.zero,
          tapTargetSize: MaterialTapTargetSize.shrinkWrap,
        ),
        child: Text(
          isArabic ? 'عرض السجل كامل' : 'View full log',
          style: const TextStyle(fontSize: 10, fontWeight: FontWeight.w700),
        ),
      ),
      child: report.logs.isEmpty
          ? Text(
              isArabic
                  ? 'لا توجد إجراءات مسجلة بعد.'
                  : 'No recorded actions yet.',
              style: TextStyle(color: AppColors.textSecondary, fontSize: 12),
            )
          : Column(
              children: [
                for (final log in report.logs)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 9),
                    child: productReportsLogItem(log, l10n),
                  ),
              ],
            ),
    );
  }
}

bool get productReportsRemote => AuthSession.isSignedIn;

/// Complaints = tickets reaching the new products supervisor from
/// `api/Supporter/Inbox`.
Future<ProductReportsComplaintStats> productReportsLoadComplaints() async {
  final inbox = SupportInboxApiDataSource(
    apiConsumer: sl<ApiConsumer>(instanceName: 'berwah'),
  );
  final open = await inbox.load(status: 'open');
  final closed = await inbox.load(status: 'closed');
  final now = DateTime.now();
  return ProductReportsComplaintStats(
    open: open.length,
    overdue: open
        .where((t) => now.difference(t.createdAt) > const Duration(hours: 24))
        .length,
    closed: closed.length,
  );
}

const productReportsEmpty = ProductReport(
  reviewed: 0,
  approved: 0,
  declined: 0,
  suspended: 0,
  pending: 0,
  approvalRate: 0,
  rejectionRate: 0,
  logs: [],
);

Widget productReportsCountRow(String label, int value, {bool alert = false}) => Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        children: [
          Expanded(child: Text(label, style: const TextStyle(fontSize: 12))),
          CountText(
            '$value',
            style: TextStyle(
              fontWeight: FontWeight.w800,
              color:
                  alert && value > 0 ? AppColors.dangerDark : AppColors.ink,
            ),
          ),
        ],
      ),
    );

Widget productReportsDecisionsSection(ProductReport report, bool isArabic) {
  return productReportsSectionCard(
    title: isArabic ? 'القرارات في الفترة' : 'Decisions in period',
    icon: Icons.fact_check_outlined,
    child: Column(
      children: [
        productReportsCountRow(isArabic ? 'معتمدة' : 'Approved', report.approved),
        productReportsCountRow(isArabic ? 'مرفوضة' : 'Rejected', report.declined),
        productReportsCountRow(isArabic ? 'موقوفة / معلّقة' : 'Suspended', report.suspended),
        const Divider(),
        productReportsCountRow(
          isArabic ? 'في انتظار المراجعة الآن' : 'Waiting for review now',
          report.pending,
          alert: report.pending > 10,
        ),
      ],
    ),
  );
}

Widget productReportsCategoriesSection(ProductReport report, bool isArabic) {
  const colors = [
    Color(0xFF2E7D6B),
    Color(0xFF3F6FB5),
    Color(0xFFB5833F),
    Color(0xFF8A4FB0),
    Color(0xFFB5463F),
    Color(0xFF4F8AB0),
  ];
  return productReportsSectionCard(
    title: isArabic ? 'توزيع الإعلانات حسب القسم' : 'Ads by category',
    icon: Icons.category_outlined,
    child: report.categories.isEmpty
        ? Text(
            isArabic
                ? 'لا توجد إعلانات في هذه الفترة.'
                : 'No ads in this period.',
            style: TextStyle(color: AppColors.textSecondary, fontSize: 12),
          )
        : Column(
            children: [
              for (var i = 0; i < report.categories.length; i++)
                Padding(
                  padding: const EdgeInsets.only(bottom: 12),
                  child: productReportsCategoryRow(
                    report.categories[i],
                    colors[i % colors.length],
                    isArabic,
                  ),
                ),
            ],
          ),
  );
}

Widget productReportsCategoryRow(
  ProductReportCategory data,
  Color color,
  bool isArabic,
) {
  final parts = [
    if (data.approved > 0) '${isArabic ? 'معتمد' : 'Approved'} ${data.approved}',
    if (data.rejected > 0) '${isArabic ? 'مرفوض' : 'Rejected'} ${data.rejected}',
    if (data.suspended > 0)
      '${isArabic ? 'موقوف' : 'Suspended'} ${data.suspended}',
    if (data.pending > 0)
      '${isArabic ? 'قيد المراجعة' : 'Pending'} ${data.pending}',
  ];
  return Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Row(
        children: [
          MotionIcon(Icons.folder_outlined, size: 15, color: color),
          const SizedBox(width: 6),
          Expanded(
            child: Text(
              data.name,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                color: AppColors.ink,
                fontSize: 11,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
          const SizedBox(width: 5),
          CountText(
            '${data.percent.round()}%',
            style: TextStyle(
              color: AppColors.ink,
              fontSize: 11,
              fontWeight: FontWeight.w800,
            ),
          ),
          const SizedBox(width: 4),
          Text(
            '(${data.count})',
            style: TextStyle(color: AppColors.textSecondary, fontSize: 9),
          ),
        ],
      ),
      const SizedBox(height: 6),
      ClipRRect(
        borderRadius: BorderRadius.circular(8),
        child: LinearProgressIndicator(
          value: (data.percent / 100).clamp(0.0, 1.0),
          minHeight: 8,
          backgroundColor: AppColors.surfaceHighlight,
          valueColor: AlwaysStoppedAnimation(color),
        ),
      ),
      if (parts.isNotEmpty) ...[
        const SizedBox(height: 4),
        Text(
          parts.join(' • '),
          style: TextStyle(color: AppColors.textSecondary, fontSize: 9),
        ),
      ],
    ],
  );
}

Widget productReportsPromotionsSection(ProductReport report, bool isArabic) {
  final p = report.promotions;
  return productReportsSectionCard(
    title: isArabic ? 'الترويج' : 'Promotions',
    icon: Icons.campaign_outlined,
    child: Column(
      children: [
        productReportsCountRow(isArabic ? 'طلبات إعلان مميز' : 'Featured requests',
            p.featuredRequests),
        productReportsCountRow(isArabic ? 'طلبات VIP' : 'VIP requests', p.vipRequests),
        productReportsCountRow(
          isArabic ? 'الإيراد (طلبات مقبولة)' : 'Revenue (approved)',
          p.revenue.round(),
        ),
        const Divider(),
        productReportsCountRow(isArabic ? 'طلبات ترويج منتظرة قرارك' : 'Requests awaiting you',
            p.pendingRequests,
            alert: true),
        productReportsCountRow(isArabic ? 'مميز شغّال الآن' : 'Featured running',
            p.runningFeatured),
        productReportsCountRow(
            isArabic
                ? 'VIP شغّال الآن (الحد ${p.vipLimit})'
                : 'VIP running (limit ${p.vipLimit})',
            p.runningVip),
        productReportsCountRow(isArabic ? 'VIP في الانتظار' : 'VIP waiting', p.waitingVip),
      ],
    ),
  );
}

Widget productReportsLogItem(ProductReportLog log, AppLocalizations l10n) {
  final type = log.actionType;
  final isApproved = type.contains('اعتماد');
  final isRejected = type.contains('رفض');
  final color = isApproved
      ? AppColors.infoDark
      : isRejected
          ? AppColors.danger
          : AppColors.textSecondary;
  final icon = isApproved
      ? Icons.check
      : isRejected
          ? Icons.close
          : Icons.pause_circle_outline;
  return Container(
    padding: const EdgeInsets.all(10),
    decoration: BoxDecoration(
      color: AppColors.surfaceLight,
      borderRadius: BorderRadius.circular(13),
    ),
    child: Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        MotionIcon(icon, size: 18, color: color),
        const SizedBox(width: 8),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                l10n.productReportActionHeadline(log.adNumber),
                style: TextStyle(
                  color: AppColors.ink,
                  fontSize: 10,
                  fontWeight: FontWeight.w800,
                ),
              ),
              const SizedBox(height: 3),
              Text(
                log.title,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(color: AppColors.textSecondary, fontSize: 9),
              ),
              if (log.reason.trim().isNotEmpty) ...[
                const SizedBox(height: 4),
                Text(
                  log.reason,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(color: color, fontSize: 9),
                ),
              ],
              if (log.supervisorName.isNotEmpty) ...[
                const SizedBox(height: 4),
                Text(
                  log.supervisorName,
                  style: TextStyle(
                      color: AppColors.textMuted,
                      fontSize: 8.5,
                      fontWeight: FontWeight.w600),
                ),
              ],
            ],
          ),
        ),
        const SizedBox(width: 7),
        Column(
          crossAxisAlignment: CrossAxisAlignment.end,
          children: [
            productReportsSmallTag(type),
            const SizedBox(height: 5),
            Text(
              log.timeAgo,
              style: TextStyle(color: AppColors.textSecondary, fontSize: 8),
            ),
          ],
        ),
      ],
    ),
  );
}

Widget productReportsDataNote(AppLocalizations l10n) {
  return Container(
    padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
    decoration: BoxDecoration(
      color: AppColors.surfaceLight,
      borderRadius: BorderRadius.circular(18),
    ),
    child: Row(
      children: [
        MotionIcon(Icons.shield_outlined, size: 17, color: AppColors.info),
        const SizedBox(width: 7),
        Expanded(
          child: Text(
            l10n.productReportDataNote,
            style: TextStyle(color: AppColors.textSecondary, fontSize: 9),
          ),
        ),
        MotionIcon(Icons.circle, size: 6, color: AppColors.info),
      ],
    ),
  );
}

Widget productReportsSectionCard({
  required String title,
  required IconData icon,
  required Widget child,
  Widget? trailing,
}) {
  return Container(
    padding: const EdgeInsets.all(14),
    decoration: productReportsCardDecoration(),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            MotionIcon(icon, color: AppColors.info, size: 19),
            const SizedBox(width: 7),
            Expanded(
              child: Text(
                title,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  color: AppColors.ink,
                  fontSize: 15,
                  fontWeight: FontWeight.w800,
                ),
              ),
            ),
            if (trailing != null) ...[
              const SizedBox(width: 5),
              trailing,
            ],
          ],
        ),
        const SizedBox(height: 12),
        child,
      ],
    ),
  );
}

Widget productReportsSmallTag(String value) {
  return Container(
    padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 4),
    decoration: BoxDecoration(
      color: AppColors.surface,
      borderRadius: BorderRadius.circular(10),
    ),
    child: Text(
      value,
      maxLines: 1,
      softWrap: false,
      style: TextStyle(
        color: AppColors.textSecondary,
        fontSize: 8,
        fontWeight: FontWeight.w600,
      ),
    ),
  );
}

BoxDecoration productReportsCardDecoration() => BoxDecoration(
      color: AppColors.surface,
      borderRadius: BorderRadius.circular(16),
      border: Border.all(color: AppColors.surfaceLight),
      boxShadow: [
        BoxShadow(
          color: Colors.black.withValues(alpha: .025),
          blurRadius: 10,
          offset: const Offset(0, 3),
        ),
      ],
    );
