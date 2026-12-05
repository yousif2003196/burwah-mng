import 'package:flutter/material.dart';

import 'package:barwah_app/core/di/injection_container.dart';
import 'package:barwah_app/core/theme/app_colors.dart';
import 'package:barwah_app/features/head_supervisor/data/datasources/head_supervisor_api_data_source.dart';
import 'package:barwah_app/features/head_supervisor/presentation/utils/head_supervisor_text.dart';
import 'package:barwah_app/features/head_supervisor/presentation/widgets/overview/overview_workflow_chart.dart';

/// رسم سير العمل عند رئيس المشرفين مقسّم حسب مدير الحركة لكل محافظة (القرار 5):
/// فلتر بالمحافظة فوق نفس الرسم ([HeadOverviewWorkflowChart])، وتحته توزيع
/// قرارات آخر 7 أيام على مديرين الحركة. «كل المحافظات» = الرسم العام [days]/[trends].
class HeadWorkflowByGovernorate extends StatefulWidget {
  const HeadWorkflowByGovernorate({super.key, required this.days, required this.trends});

  final List<DateTime> days;
  final Map<String, List<int>> trends;

  @override
  State<HeadWorkflowByGovernorate> createState() => _HeadWorkflowByGovernorateState();
}

class _ManagerTrend {
  _ManagerTrend(Map<String, dynamic> j)
      : managerId = (j['managerId'] as num?)?.toInt(),
        managerName = '${j['managerName'] ?? ''}',
        governorate = '${j['governorate'] ?? ''}',
        governorateEn = '${j['governorateEn'] ?? j['governorate'] ?? ''}',
        supervisors = (j['supervisorsCount'] as num?)?.toInt() ?? 0,
        trend = [
          for (final d in (j['trend'] is List ? j['trend'] as List : const []).whereType<Map>())
            Map<String, dynamic>.from(d),
        ];

  final int? managerId;
  final String managerName;
  final String governorate;
  final String governorateEn;
  final int supervisors;
  final List<Map<String, dynamic>> trend;

  String get key => managerId == null ? 'none' : 'tm:$managerId';

  static int _n(Object? v) => v is num ? v.toInt() : int.tryParse('$v') ?? 0;

  List<int> series(String dept) => [for (final d in trend) _n(d[dept])];

  int total(String dept) => series(dept).fold(0, (a, b) => a + b);

  int get allTotal => ['merchant', 'wasalny', 'products', 'services'].fold(0, (a, d) => a + total(d));

  List<DateTime> get days => [for (final d in trend) DateTime.tryParse('${d['date']}') ?? DateTime.now()];

  Map<String, List<int>> get trends => {
        'التجار': series('merchant'),
        'وصلني': series('wasalny'),
        'المنتجات': series('products'),
        'الخدمات': series('services'),
      };
}

class _HeadWorkflowByGovernorateState extends State<HeadWorkflowByGovernorate> {
  late Future<List<_ManagerTrend>> _rows;
  String _selected = 'all';

  @override
  void initState() {
    super.initState();
    _rows = _load();
  }

  @override
  void didUpdateWidget(covariant HeadWorkflowByGovernorate oldWidget) {
    super.didUpdateWidget(oldWidget);
    // الشاشة اتحدثت: نجيب التوزيع من جديد.
    if (!identical(oldWidget.trends, widget.trends)) _rows = _load();
  }

  Future<List<_ManagerTrend>> _load() async {
    if (!HeadSupervisorApiDataSource.canUse) return const [];
    final rows = await sl<HeadSupervisorApiDataSource>().getWorkflowByGovernorate();
    return [for (final r in rows) _ManagerTrend(r)];
  }

  String _t(String ar, String en) => headSupervisorText(context, arabic: ar, english: en);

  String _label(_ManagerTrend r) {
    if (r.managerId == null) return _t('بدون مدير حركة', 'No traffic manager');
    final gov = _t(r.governorate, r.governorateEn);
    return gov.isEmpty ? r.managerName : '$gov · ${r.managerName}';
  }

  static String _deptEn(String key) => switch (key) {
        'merchant' => 'Merchants',
        'wasalny' => 'Wasalny',
        'products' => 'Products',
        _ => 'Services',
      };

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<List<_ManagerTrend>>(
      future: _rows,
      builder: (context, snap) {
        final rows = snap.data ?? const <_ManagerTrend>[];
        final selected = rows.where((r) => r.key == _selected).firstOrNull;
        final days = selected?.days ?? widget.days;
        final trends = selected?.trends ?? widget.trends;
        return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          if (rows.isNotEmpty) ...[
            SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: Row(children: [
                _chip('all', _t('كل المحافظات', 'All governorates')),
                for (final r in rows) _chip(r.key, _label(r)),
              ]),
            ),
            const SizedBox(height: 8),
          ],
          HeadOverviewWorkflowChart(days: days, trends: trends),
          if (snap.hasError)
            Padding(
              padding: const EdgeInsets.only(top: 6),
              child: TextButton.icon(
                onPressed: () => setState(() => _rows = _load()),
                icon: const Icon(Icons.refresh, size: 18),
                label: Text(_t('تعذر تحميل التوزيع على مديرين الحركة، إعادة المحاولة',
                    'Could not load the traffic managers breakdown, retry')),
              ),
            ),
          if (rows.isNotEmpty) ...[
            const SizedBox(height: 10),
            _breakdown(rows),
          ],
        ]);
      },
    );
  }

  Widget _chip(String key, String label) => Padding(
        padding: const EdgeInsetsDirectional.only(end: 6),
        child: ChoiceChip(
          label: Text(label, style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w700)),
          selected: _selected == key,
          onSelected: (_) => setState(() => _selected = key),
        ),
      );

  Widget _breakdown(List<_ManagerTrend> rows) {
    final sorted = [...rows]..sort((a, b) => b.allTotal.compareTo(a.allTotal));
    final max = sorted.isEmpty ? 0 : sorted.first.allTotal;
    const depts = <(String, String)>[
      ('merchant', 'التجار'),
      ('wasalny', 'وصلني'),
      ('products', 'المنتجات'),
      ('services', 'الخدمات'),
    ];
    final colors = <String, Color>{
      'merchant': AppColors.primaryDark,
      'wasalny': AppColors.info,
      'products': AppColors.success,
      'services': AppColors.warning,
    };
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: AppColors.surface,
        border: Border.all(color: AppColors.cardBorder),
        borderRadius: BorderRadius.circular(20),
      ),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Text(_t('الإجراءات حسب مدير الحركة', 'Actions by traffic manager'),
            style: TextStyle(fontSize: 15, fontWeight: FontWeight.w800, color: AppColors.ink)),
        const SizedBox(height: 3),
        Text(_t('قرارات مشرفين كل محافظة • آخر 7 أيام', "Each governorate's supervisor decisions • Last 7 days"),
            style: TextStyle(fontSize: 11, color: AppColors.textSecondary)),
        const SizedBox(height: 10),
        for (final r in sorted)
          InkWell(
            borderRadius: BorderRadius.circular(12),
            onTap: () => setState(() => _selected = _selected == r.key ? 'all' : r.key),
            child: Container(
              padding: const EdgeInsets.symmetric(vertical: 8, horizontal: 6),
              decoration: BoxDecoration(
                color: _selected == r.key ? AppColors.infoLight : null,
                borderRadius: BorderRadius.circular(12),
              ),
              child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                Row(children: [
                  Expanded(
                    child: Text(_label(r),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(fontSize: 13, fontWeight: FontWeight.w800, color: AppColors.ink)),
                  ),
                  Text(_t('${r.supervisors} مشرف · ${r.allTotal} إجراء', '${r.supervisors} supervisors · ${r.allTotal} actions'),
                      style: TextStyle(fontSize: 11.5, color: AppColors.textSecondary, fontWeight: FontWeight.w600)),
                ]),
                const SizedBox(height: 6),
                ClipRRect(
                  borderRadius: BorderRadius.circular(6),
                  child: SizedBox(
                    height: 8,
                    child: Row(children: [
                      for (final (key, _) in depts)
                        if (r.total(key) > 0) Expanded(flex: r.total(key), child: ColoredBox(color: colors[key]!)),
                      if (max > r.allTotal || r.allTotal == 0)
                        Expanded(
                          flex: r.allTotal == 0 ? 1 : max - r.allTotal,
                          child: ColoredBox(color: AppColors.cardBorder),
                        ),
                    ]),
                  ),
                ),
                const SizedBox(height: 4),
                Wrap(spacing: 10, children: [
                  for (final (key, ar) in depts)
                    if (r.total(key) > 0)
                      Text('${_t(ar, _deptEn(key))} ${r.total(key)}',
                          style: TextStyle(fontSize: 10.5, color: colors[key], fontWeight: FontWeight.w700)),
                ]),
              ]),
            ),
          ),
      ]),
    );
  }
}
