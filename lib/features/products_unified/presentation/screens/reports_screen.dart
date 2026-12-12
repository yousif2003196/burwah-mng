import 'package:dartz/dartz.dart' show Either;
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import 'package:barwah_app/core/di/injection_container.dart';
import 'package:barwah_app/core/errors/failures.dart';
import 'package:barwah_app/core/state/remote_cubit.dart';
import 'package:barwah_app/core/utils/csv_exporter.dart';
import 'package:barwah_app/core/widgets/ops_ui.dart';
import 'package:barwah_app/features/products_unified/data/products_models.dart';
import 'package:barwah_app/features/products_unified/data/products_unified_api.dart';
import 'package:barwah_app/features/products_unified/presentation/screens/account_tab.dart';
import 'package:barwah_app/features/products_unified/presentation/widgets/products_ui.dart';

/// تقارير الأداء حسب الفترة، مع تقسيم جديد/مستعمل وتصدير CSV.
class ReportsScreen extends StatefulWidget {
  const ReportsScreen({super.key});

  @override
  State<ReportsScreen> createState() => _ReportsScreenState();
}

class _ReportsScreenState extends State<ReportsScreen> {
  final _api = sl<ProductsUnifiedApi>();
  late final _cubit = RemoteCubit<ProductsReport>(_load)..load();
  ConditionFilter _condition = ConditionFilter.all;
  String _period = 'month';
  DateTimeRange? _range;
  bool _exporting = false;

  Future<Either<Failure, ProductsReport>> _load() =>
      _api.report(condition: _condition, period: _period, from: _range?.start, to: _range?.end);

  @override
  void dispose() {
    _cubit.close();
    super.dispose();
  }

  void _apply(VoidCallback change) {
    setState(change);
    _cubit.load();
  }

  Future<void> _pickRange() async {
    final now = DateTime.now();
    final picked = await showDateRangePicker(
      context: context,
      firstDate: DateTime(2023),
      lastDate: now,
      initialDateRange: _range ?? DateTimeRange(start: now.subtract(const Duration(days: 7)), end: now),
    );
    if (picked == null || !mounted) return;
    _apply(() {
      _range = picked;
      _period = 'custom';
    });
  }

  void _setPeriod(String period) => _apply(() {
        _period = period;
        _range = null;
      });

  Future<void> _export(ProductsReport report) async {
    setState(() => _exporting = true);
    final rows = reportRows(context, report);
    try {
      await CsvExporter.share(
        fileName: 'products_report_${CsvExporter.stamp()}.csv',
        title: tr(context, 'تقرير مشرف المنتجات', 'Products supervisor report'),
        headers: [
          tr(context, 'البند', 'Item'),
          tr(context, 'الإجمالي', 'Total'),
          tr(context, 'جديد', 'New'),
          tr(context, 'مستعمل', 'Used'),
        ],
        rows: rows,
      );
    } on Object catch (error) {
      debugPrint('Report export failed: $error');
      if (mounted) showProductsMessage(context, tr(context, 'تعذر تصدير الملف', 'Could not export'), ok: false);
    }
    if (mounted) setState(() => _exporting = false);
  }

  @override
  Widget build(BuildContext context) => BlocBuilder<RemoteCubit<ProductsReport>, RemoteState<ProductsReport>>(
        bloc: _cubit,
        builder: (context, _) {
          final report = _cubit.data;
          return ProductsPage(
            title: tr(context, 'التقارير', 'Reports'),
            subtitle: report == null ? null : '${dateOf(report.from)} - ${dateOf(report.to)}',
            bottom: [
              ProductAction(
                label: tr(context, 'تصدير CSV', 'Export CSV'),
                icon: Icons.file_download_outlined,
                height: 46,
                busy: _exporting,
                onPressed: report == null ? null : () => _export(report),
              ),
            ],
            body: OpsRemoteList<ProductsReport>(
              cubit: _cubit,
              padding: kProductsPagePadding,
              header: _header(),
              builder: (context, r) => [_ReportBody(report: r)],
            ),
          );
        },
      );

  List<Widget> _header() {
    final periods = {
      'today': tr(context, 'النهارده', 'Today'),
      'week': tr(context, 'الأسبوع', 'Week'),
      'month': tr(context, 'الشهر', 'Month'),
      'all': tr(context, 'الكل', 'All'),
    };
    final range = _range;
    return [
      OpsChips(chips: [
        for (final p in periods.entries)
          OpsChipData(p.value, selected: _period == p.key, onTap: () => _setPeriod(p.key)),
        OpsChipData(
          range == null
              ? tr(context, 'فترة مخصوصة', 'Custom')
              : '${dateOf(range.start)} - ${dateOf(range.end)}',
          selected: _period == 'custom',
          onTap: _pickRange,
        ),
      ]),
      ConditionFilterBar(value: _condition, onChanged: (c) => _apply(() => _condition = c)),
    ];
  }
}

/// صفوف ملف الـ CSV.
List<List<String>> reportRows(BuildContext context, ProductsReport r) {
  List<String> split(String label, SplitCount s) => [label, '${s.all}', '${s.fresh}', '${s.used}'];
  List<String> single(String label, Object? value) => [label, '${value ?? ''}', '', ''];
  return [
    single(tr(context, 'من', 'From'), dateOf(r.from)),
    single(tr(context, 'إلى', 'To'), dateOf(r.to)),
    split(tr(context, 'إعلانات اتراجعت', 'Ads reviewed'), r.reviewed),
    single(tr(context, 'اتقبل', 'Approved'), r.approved),
    single(tr(context, 'اترفض', 'Rejected'), r.rejected),
    single(tr(context, 'اتعلّق', 'On hold'), r.suspended),
    single(tr(context, 'طلب تعديل', 'Edits requested'), r.editRequested),
    single(tr(context, 'نسبة القبول %', 'Acceptance %'), r.approvalRate?.round()),
    single(tr(context, 'متوسط وقت المراجعة (دقيقة)', 'Average review (minutes)'), r.averageMinutes?.round()),
    single(tr(context, 'إيراد الترويج (ج.م)', 'Promotion revenue (EGP)'), r.promotionRevenue),
    for (final c in r.categories) split('${tr(context, 'قسم', 'Category')}: ${c.name}', c.count),
    for (final row in complaintCounts(context, r)) single(row.$1, row.$2),
    for (final row in purchaseCounts(context, r)) single(row.$1, row.$2),
  ];
}

List<(String, int)> complaintCounts(BuildContext context, ProductsReport r) => [
      (tr(context, 'شكاوى وصلت', 'Complaints received'), r.complaints['received'] ?? 0),
      (tr(context, 'شكاوى اتحلت', 'Complaints solved'), r.complaints['solved'] ?? 0),
      (tr(context, 'شكاوى اتصعّدت', 'Complaints escalated'), r.complaints['escalated'] ?? 0),
      (tr(context, 'مفتوحة دلوقتي', 'Open now'), r.complaints['openNow'] ?? 0),
    ];

List<(String, int)> purchaseCounts(BuildContext context, ProductsReport r) => [
      (tr(context, 'طلبات شراء اتعتمدت', 'Purchases approved'), r.purchases['approved'] ?? 0),
      (tr(context, 'طلبات شراء اترفضت', 'Purchases rejected'), r.purchases['rejected'] ?? 0),
      (tr(context, 'طلبات شراء اتجمدت', 'Purchases frozen'), r.purchases['frozen'] ?? 0),
      (tr(context, 'مستنية مراجعة', 'Waiting'), r.purchases['pendingNow'] ?? 0),
    ];

class _ReportBody extends StatelessWidget {
  const _ReportBody({required this.report});
  final ProductsReport report;

  @override
  Widget build(BuildContext context) {
    final r = report;
    final biggest = r.categories.fold(0, (max, c) => c.count.all > max ? c.count.all : max);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        ProductsStatsRow(tiles: [
          ProductsStatTile(
            dark: true,
            value: '${r.reviewed.all}',
            label: tr(context, 'إعلانات اتراجعت', 'Ads reviewed'),
            detail: splitText(context, r.reviewed),
          ),
          ProductsStatTile(
            value: percentText(r.approvalRate),
            label: tr(context, 'نسبة القبول', 'Acceptance rate'),
            detail: tr(context, '${r.approved} قبول · ${r.rejected} رفض', '${r.approved} yes · ${r.rejected} no'),
          ),
        ]),
        ProductsStatsRow(tiles: [
          ProductsStatTile(
            value: durationText(context, r.averageMinutes),
            label: tr(context, 'متوسط وقت المراجعة', 'Average review time'),
          ),
          ProductsStatTile(
            value: egp(context, r.promotionRevenue),
            label: tr(context, 'إيراد الترويج', 'Promotion revenue'),
          ),
        ]),
        OpsSectionTitle(tr(context, 'حسب القسم', 'By category'), trailing: const SplitLegend()),
        OpsCard(
          child: r.categories.isEmpty
              ? Text(tr(context, 'مفيش مراجعات في الفترة دي', 'No reviews in this period'), style: cardMetaStyle)
              : Column(children: [
                  for (final c in r.categories)
                    Padding(
                      padding: const EdgeInsets.symmetric(vertical: 6),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          Row(children: [
                            Expanded(
                              child: Text(c.name, maxLines: 1, overflow: TextOverflow.ellipsis, style: cardTitleStyle),
                            ),
                            Text('${c.count.all}', style: cardPriceStyle),
                          ]),
                          const SizedBox(height: 5),
                          SplitBar(split: c.count, height: 10, fraction: biggest == 0 ? 0 : c.count.all / biggest),
                          const SizedBox(height: 3),
                          Text(splitText(context, c.count), style: cardMetaStyle),
                        ],
                      ),
                    ),
                ]),
        ),
        OpsSectionTitle(tr(context, 'الشكاوى وطلبات الشراء', 'Complaints and purchases')),
        InfoGrid(items: [
          for (final row in [...complaintCounts(context, r), ...purchaseCounts(context, r)]) (row.$1, '${row.$2}'),
        ]),
      ],
    );
  }
}
