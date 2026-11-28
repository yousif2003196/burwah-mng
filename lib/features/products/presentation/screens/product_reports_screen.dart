import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'package:barwah_app/core/widgets/brand_refresh_indicator.dart';
import 'package:barwah_app/core/di/injection_container.dart';
import 'package:barwah_app/core/theme/app_colors.dart';
import 'package:barwah_app/core/utils/csv_exporter.dart';
import 'package:barwah_app/core/widgets/motion_icon.dart';
import 'package:barwah_app/core/widgets/scroll_fx.dart';
import 'package:barwah_app/features/products/domain/entities/product_report.dart';
import 'package:barwah_app/features/products/domain/entities/product_supervisor_audit_entry.dart';
import 'package:barwah_app/features/products/domain/repositories/product_supervisor_audit_repository.dart';
import 'package:barwah_app/features/products/presentation/controllers/product_report_cubit.dart';
import 'package:barwah_app/features/products/presentation/controllers/product_report_state.dart';
import 'package:barwah_app/l10n/app_localizations.dart';
import 'package:barwah_app/features/products/presentation/widgets/product_reports/product_reports_sections.dart';
import 'package:barwah_app/features/products/presentation/widgets/product_reports/product_reports_header.dart';
import 'package:barwah_app/features/products/presentation/widgets/product_reports/product_reports_metrics.dart';

class ProductReportsScreen extends StatefulWidget {
  const ProductReportsScreen({super.key});

  @override
  State<ProductReportsScreen> createState() => _ProductReportsScreenState();
}

class _ProductReportsScreenState extends State<ProductReportsScreen> {
  ProductReportsReportPeriod _period = ProductReportsReportPeriod.week;
  DateTimeRange? _customRange;

  ProductReport? _report;
  bool _loading = false;
  bool _failed = false;
  ProductReportCubit? _reportCubit;

  /// For demo mode only (without a real sign-in).
  List<ProductSupervisorAuditEntry> _auditEntries = [];

  Future<ProductReportsComplaintStats>? _complaintsFuture;

  String get _apiPeriod => switch (_period) {
        ProductReportsReportPeriod.today => 'today',
        ProductReportsReportPeriod.week => 'week',
        ProductReportsReportPeriod.month => 'month',
        ProductReportsReportPeriod.all => 'all',
        ProductReportsReportPeriod.custom => 'custom',
      };

  @override
  void initState() {
    super.initState();
    if (productReportsRemote) {
      _reportCubit = sl<ProductReportCubit>();
      _complaintsFuture = productReportsLoadComplaints();
    } else {
      _loadLocalEntries();
    }
    _loadReport();
  }

  @override
  void dispose() {
    _reportCubit?.close();
    super.dispose();
  }

  // ---------------------------------------------------------------- data

  Future<void> _loadReport() async {
    final cubit = _reportCubit;
    if (cubit == null) return;
    if (_period == ProductReportsReportPeriod.custom && _customRange == null) return;
    setState(() {
      _loading = true;
      _failed = false;
    });
    await cubit.load(
      _apiPeriod,
      from: _customRange?.start,
      to: _customRange?.end,
    );
    if (!mounted) return;
    final state = cubit.state;
    // A newer request is still running: leave the result to it.
    if (state is ProductReportLoading) return;
    setState(() {
      _loading = false;
      if (state is ProductReportLoaded && state.period == _apiPeriod) {
        _report = state.report;
      } else if (state is ProductReportLoadFailure) {
        _failed = true;
      }
    });
  }

  Future<void> _loadLocalEntries() async {
    try {
      final entries = await sl<ProductSupervisorAuditRepository>().getEntries();
      if (!mounted) return;
      setState(() => _auditEntries = entries);
    } catch (error, stackTrace) {
      FlutterError.reportError(FlutterErrorDetails(
        exception: error,
        stack: stackTrace,
        library: 'product reports audit loading',
      ));
    }
  }

  /// Local fallback for demo mode: a report built from the decisions log stored
  /// on the device.
  ProductReport _localReport() {
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    DateTime? start;
    DateTime end = now;
    switch (_period) {
      case ProductReportsReportPeriod.today:
        start = today;
      case ProductReportsReportPeriod.week:
        start = today.subtract(Duration(days: today.weekday - 1));
      case ProductReportsReportPeriod.month:
        start = DateTime(now.year, now.month);
      case ProductReportsReportPeriod.all:
        start = null;
      case ProductReportsReportPeriod.custom:
        final r = _customRange;
        if (r != null) {
          start = DateTime(r.start.year, r.start.month, r.start.day);
          end = DateTime(r.end.year, r.end.month, r.end.day, 23, 59, 59);
        } else {
          start = today;
        }
    }
    const keys = {
      'product_approved',
      'product_hidden',
      'product_rejected',
      'product_suspended',
    };
    final rows = _auditEntries.where((e) =>
        keys.contains(e.actionKey) &&
        (start == null || !e.occurredAt.isBefore(start)) &&
        !e.occurredAt.isAfter(end));
    final approved = rows.where((e) => e.actionKey == 'product_approved').length;
    final suspended =
        rows.where((e) => e.actionKey == 'product_suspended').length;
    final rejected = rows.length - approved - suspended;
    final total = rows.length;
    double rate(int n) => total == 0 ? 0 : n * 100 / total;
    return ProductReport(
      reviewed: total,
      approved: approved,
      declined: rejected,
      suspended: suspended,
      pending: 0,
      approvalRate: rate(approved),
      rejectionRate: rate(rejected),
      logs: const [],
    );
  }

  ProductReport get _current => _report ?? (productReportsRemote ? productReportsEmpty : _localReport());

  // --------------------------------------------------------------- build

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final isArabic = l10n.localeName.startsWith('ar');
    final report = _current;

    return Scaffold(
      backgroundColor: AppColors.scaffold,
      body: BrandRefreshIndicator(
        onRefresh: () async {
          if (productReportsRemote) {
            setState(() => _complaintsFuture = productReportsLoadComplaints());
          }
          await _loadReport();
        },
        child: ListView(
          physics: const AlwaysScrollableScrollPhysics(),
          padding: const EdgeInsets.fromLTRB(20, 12, 20, 24),
          children: [
            ScrollFx(child: ProductReportsReportHeading(l10n: l10n, report: report, isArabic: isArabic, showExportDialog: _showExportDialog)),
            const SizedBox(height: 14),
            ScrollFx(child: ProductReportsPeriodSelector(l10n: l10n, isArabic: isArabic, period: _period, customRange: _customRange, selectPeriod: _selectPeriod)),
            if (_loading) ...[
              const SizedBox(height: 10),
              const LinearProgressIndicator(minHeight: 2),
            ],
            if (_failed) ...[
              const SizedBox(height: 10),
              ProductReportsErrorBanner(isArabic: isArabic, loadReport: _loadReport),
            ],
            const SizedBox(height: 18),
            ScrollFx(child: ProductReportsMetrics(report: report, l10n: l10n, isArabic: isArabic)),
            const SizedBox(height: 18),
            ScrollFx(child: productReportsDecisionsSection(report, isArabic)),
            if (productReportsRemote) ...[
              const SizedBox(height: 18),
              ScrollFx(child: ProductReportsComplaintsSection(isArabic: isArabic, complaintsFuture: _complaintsFuture)),
            ],
            const SizedBox(height: 18),
            ScrollFx(child: productReportsCategoriesSection(report, isArabic)),
            if (productReportsRemote) ...[
              const SizedBox(height: 18),
              ScrollFx(child: productReportsPromotionsSection(report, isArabic)),
            ],
            const SizedBox(height: 18),
            ScrollFx(child: ProductReportsAuditSection(report: report, l10n: l10n, isArabic: isArabic)),
            const SizedBox(height: 16),
            ScrollFx(child: productReportsDataNote(l10n)),
          ],
        ),
      ),
    );
  }

  Future<void> _selectPeriod(ProductReportsReportPeriod period) async {
    if (period == ProductReportsReportPeriod.custom) {
      final now = DateTime.now();
      final range = await showDateRangePicker(
        context: context,
        firstDate: DateTime(now.year - 3),
        lastDate: now,
        initialDateRange: _customRange ??
            DateTimeRange(
              start: now.subtract(const Duration(days: 6)),
              end: now,
            ),
      );
      if (range == null || !mounted) return;
      setState(() {
        _customRange = range;
        _period = period;
        _report = null;
      });
      _loadReport();
      return;
    }
    setState(() {
      _period = period;
      _report = null;
    });
    _loadReport();
  }

  // ------------------------------------------------------------- metrics

  // ----------------------------------------------------------- sections

  // -------------------------------------------------------------- export

  Future<void> _showExportDialog(
    AppLocalizations l10n,
    ProductReport report,
    bool isArabic,
  ) async {
    final avg = productReportsAverageText(report.averageMinutes, l10n);
    final avgText = avg.$2 == null ? avg.$1 : '${avg.$1} ${avg.$2}';
    final p = report.promotions;

    ProductReportsComplaintStats? complaints;
    if (_complaintsFuture != null) {
      try {
        complaints = await _complaintsFuture!;
      } on Object {
        complaints = null;
      }
    }
    if (!mounted) return;

    final rows = <List<String>>[
      [l10n.productReportReviewedAds, '${report.reviewed}'],
      [l10n.productReportApprovalRate, '${report.approvalRate.round()}%'],
      [isArabic ? 'معتمدة' : 'Approved', '${report.approved}'],
      [isArabic ? 'مرفوضة' : 'Rejected', '${report.declined}'],
      [isArabic ? 'موقوفة' : 'Suspended', '${report.suspended}'],
      [isArabic ? 'في الانتظار' : 'Pending', '${report.pending}'],
      [l10n.productReportAverageReview, avgText],
      if (complaints != null) ...[
        [isArabic ? 'شكاوى مفتوحة' : 'Open complaints', '${complaints.open}'],
        [
          isArabic ? 'شكاوى متأخرة' : 'Overdue complaints',
          '${complaints.overdue}'
        ],
        [isArabic ? 'شكاوى منتهية' : 'Closed complaints', '${complaints.closed}'],
      ],
      for (final c in report.categories)
        [
          '${isArabic ? 'قسم' : 'Category'}: ${c.name}',
          '${c.count} (${c.percent.round()}%)'
        ],
      if (productReportsRemote) ...[
        [isArabic ? 'طلبات مميز' : 'Featured requests', '${p.featuredRequests}'],
        [isArabic ? 'طلبات VIP' : 'VIP requests', '${p.vipRequests}'],
        [isArabic ? 'إيراد الترويج' : 'Promotion revenue', '${p.revenue.round()}'],
      ],
    ];
    final text = [
      l10n.productReportTitle,
      for (final r in rows) '${r[0]},${r[1]}',
    ].map(productReportsEscapeCsv).join('\n');

    await showDialog<void>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text(l10n.productReportExportTitle),
        content: SingleChildScrollView(child: SelectableText(text)),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext),
            child: Text(l10n.productCancelAction),
          ),
          OutlinedButton.icon(
            onPressed: () => CsvExporter.share(
              fileName: 'products_report_${CsvExporter.stamp()}.csv',
              title: l10n.productReportTitle,
              headers: [isArabic ? 'المؤشر' : 'Metric', isArabic ? 'القيمة' : 'Value'],
              rows: rows,
            ),
            icon: const MotionIcon(Icons.share_outlined, size: 16),
            label: Text(isArabic ? 'مشاركة CSV' : 'Share CSV'),
          ),
          FilledButton.icon(
            onPressed: () async {
              await Clipboard.setData(ClipboardData(text: text));
              if (!dialogContext.mounted || !mounted) return;
              Navigator.pop(dialogContext);
              ScaffoldMessenger.of(context).showSnackBar(
                SnackBar(content: Text(l10n.productReportExportCopied)),
              );
            },
            icon: const MotionIcon(Icons.copy, size: 16),
            label: Text(l10n.productReportCopyCsv),
          ),
        ],
      ),
    );
  }

  // --------------------------------------------------------------- shell

}
