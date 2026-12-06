import 'package:flutter/material.dart';

import 'package:barwah_app/core/di/injection_container.dart';
import 'package:barwah_app/core/theme/app_colors.dart';
import 'package:barwah_app/features/head_supervisor/data/datasources/head_supervisor_api_data_source.dart';
import 'package:barwah_app/features/head_supervisor/data/datasources/head_supervisor_roster_store.dart';
import 'package:barwah_app/features/head_supervisor/presentation/screens/head_supervisor_supervisor_details_screen.dart';
import 'package:barwah_app/features/head_supervisor/presentation/screens/head_traffic_manager_screen.dart';
import 'package:barwah_app/features/head_supervisor/presentation/utils/head_supervisor_text.dart';
import 'package:barwah_app/features/head_supervisor/presentation/widgets/overview/overview_workflow_chart.dart';

/// نشاط مشرفين كل محافظة عند المدير التنفيذي: فلتر بالمحافظة فوق رسم سير
/// العمل ([HeadOverviewWorkflowChart])، وتحته سطر لكل محافظة ومديرها فيه عدد
/// قرارات مشرفينها في آخر 7 أيام مكتوب لكل قسم، وعلامة لو عنده تصعيدات مستنياه.
/// الضغط على السطر بيفلتر الرسم، و«ملف المدير» بيفتح ملف مدير الحركة.
class HeadWorkflowByGovernorate extends StatefulWidget {
  const HeadWorkflowByGovernorate({super.key, required this.days, required this.trends});

  final List<DateTime> days;
  final Map<String, List<int>> trends;

  @override
  State<HeadWorkflowByGovernorate> createState() => _HeadWorkflowByGovernorateState();
}

/// الأقسام بالترتيب: (مفتاح السيرفر، الاسم العربي، الإنجليزي).
const _depts = <(String, String, String)>[
  ('merchant', 'التجار', 'Merchants'),
  ('products', 'المنتجات', 'Products'),
  ('wasalny', 'وصلني', 'Wasalny'),
  ('services', 'الخدمات', 'Services'),
  ('couriers', 'المناديب', 'Couriers'),
];

Color _deptColor(String key) => switch (key) {
      'merchant' => AppColors.primaryDark,
      'wasalny' => AppColors.info,
      'products' => AppColors.success,
      'services' => AppColors.warning,
      _ => AppColors.danger,
    };

class _ManagerTrend {
  _ManagerTrend(Map<String, dynamic> j)
      : managerId = (j['managerId'] as num?)?.toInt(),
        managerName = '${j['managerName'] ?? ''}',
        governorate = '${j['governorate'] ?? ''}',
        governorateEn = '${j['governorateEn'] ?? j['governorate'] ?? ''}',
        supervisors = (j['supervisorsCount'] as num?)?.toInt() ?? 0,
        openEscalations = (j['openEscalations'] as num?)?.toInt() ?? 0,
        frozen = j['isFrozen'] == true,
        trend = [
          for (final d in (j['trend'] is List ? j['trend'] as List : const []).whereType<Map>())
            Map<String, dynamic>.from(d),
        ];

  final int? managerId;
  final String managerName;
  final String governorate;
  final String governorateEn;
  final int supervisors;
  final int openEscalations;
  final bool frozen;
  final List<Map<String, dynamic>> trend;

  String get key => managerId == null ? 'none' : 'tm:$managerId';

  static int _n(Object? v) => v is num ? v.toInt() : int.tryParse('$v') ?? 0;

  List<int> series(String dept) => [for (final d in trend) _n(d[dept])];

  int total(String dept) => series(dept).fold(0, (a, b) => a + b);

  int get allTotal => _depts.fold(0, (a, d) => a + total(d.$1));

  List<DateTime> get days => [for (final d in trend) DateTime.tryParse('${d['date']}') ?? DateTime.now()];

  Map<String, List<int>> get trends => {for (final (key, ar, _) in _depts) ar: series(key)};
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
    if (r.managerId == null) return _t('محافظات بدون مدير حركة', 'Governorates without a manager');
    final gov = _t(r.governorate, r.governorateEn);
    return gov.isEmpty ? r.managerName : '$gov · ${r.managerName}';
  }

  /// «كل المحافظات» = مجموع المحافظات (فيه المناديب)، ولو التوزيع مش متاح فالرسم العام.
  (List<DateTime>, Map<String, List<int>>) _allSeries(List<_ManagerTrend> rows) {
    if (rows.isEmpty || rows.first.trend.isEmpty) return (widget.days, widget.trends);
    final length = rows.first.trend.length;
    final sums = <String, List<int>>{
      for (final (key, ar, _) in _depts)
        ar: List<int>.generate(length, (i) => rows.fold(0, (a, r) {
              final s = r.series(key);
              return a + (i < s.length ? s[i] : 0);
            })),
    };
    return (rows.first.days, sums);
  }

  Future<void> _openManager(_ManagerTrend r) async {
    final id = r.managerId;
    if (id == null) return;
    try {
      final all = await HeadSupervisorRosterStore().getAll();
      final manager = all.where((s) => HeadSupervisorApiDataSource.numberFrom(s.id) == id).firstOrNull;
      if (!mounted) return;
      if (manager == null) {
        ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(content: Text(_t('مقدرناش نلاقي ملف مدير الحركة، حدّث الصفحة.', 'Manager not found, refresh.'))));
        return;
      }
      await Navigator.of(context).push(MaterialPageRoute<void>(
        builder: (pageContext) => HeadTrafficManagerScreen(
          manager: manager,
          onOpenRecord: () => Navigator.of(pageContext).push(MaterialPageRoute<void>(
            builder: (_) => HeadSupervisorSupervisorDetailsScreen(supervisor: manager),
          )),
        ),
      ));
    } catch (_) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(_t('تعذر فتح ملف مدير الحركة.', 'Could not open the manager.'))));
    }
  }

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<List<_ManagerTrend>>(
      future: _rows,
      builder: (context, snap) {
        final rows = snap.data ?? const <_ManagerTrend>[];
        final selected = rows.where((r) => r.key == _selected).firstOrNull;
        final all = _allSeries(rows);
        final days = selected?.days ?? all.$1;
        final trends = selected?.trends ?? all.$2;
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
                label: Text(_t('تعذر تحميل نشاط المحافظات، إعادة المحاولة',
                    'Could not load the governorates activity, retry')),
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
    final sorted = [...rows]..sort((a, b) {
        // اللي عنده تصعيدات مستنياه الأول، وبعدين الأكتر نشاطًا.
        final byEsc = b.openEscalations.compareTo(a.openEscalations);
        return byEsc != 0 ? byEsc : b.allTotal.compareTo(a.allTotal);
      });
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: AppColors.surface,
        border: Border.all(color: AppColors.cardBorder),
        borderRadius: BorderRadius.circular(20),
      ),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Text(_t('نشاط مشرفين كل محافظة', "Each governorate's supervisors activity"),
            style: TextStyle(fontSize: 15, fontWeight: FontWeight.w800, color: AppColors.ink)),
        const SizedBox(height: 3),
        Text(
            _t('عدد القرارات اللي أخدها مشرفين كل محافظة في آخر 7 أيام، مقسّمة على الأقسام. اضغط على المحافظة تشوف رسمها.',
                "Decisions taken by each governorate's supervisors in the last 7 days, by department. Tap one to chart it."),
            style: TextStyle(fontSize: 11, color: AppColors.textSecondary, height: 1.4)),
        const SizedBox(height: 10),
        for (final r in sorted) _row(r),
      ]),
    );
  }

  Widget _row(_ManagerTrend r) {
    final active = _selected == r.key;
    return InkWell(
      borderRadius: BorderRadius.circular(12),
      onTap: () => setState(() => _selected = active ? 'all' : r.key),
      child: Container(
        margin: const EdgeInsets.only(bottom: 6),
        padding: const EdgeInsets.symmetric(vertical: 9, horizontal: 8),
        decoration: BoxDecoration(
          color: active ? AppColors.infoLight : null,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: active ? AppColors.info : AppColors.cardBorder),
        ),
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Row(children: [
            Expanded(
              child: Text(_label(r),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(fontSize: 13, fontWeight: FontWeight.w800, color: AppColors.ink)),
            ),
            Text(_t('${r.allTotal} قرار', '${r.allTotal} decisions'),
                style: TextStyle(fontSize: 12, color: AppColors.ink, fontWeight: FontWeight.w800)),
          ]),
          const SizedBox(height: 2),
          Text(_t('${r.supervisors} مشرف', '${r.supervisors} supervisors'),
              style: TextStyle(fontSize: 11, color: AppColors.textSecondary, fontWeight: FontWeight.w600)),
          const SizedBox(height: 6),
          Wrap(spacing: 6, runSpacing: 6, children: [
            for (final (key, ar, en) in _depts)
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                decoration: BoxDecoration(
                  color: _deptColor(key).withValues(alpha: 0.1),
                  borderRadius: BorderRadius.circular(99),
                ),
                child: Row(mainAxisSize: MainAxisSize.min, children: [
                  Container(width: 7, height: 7, decoration: BoxDecoration(color: _deptColor(key), shape: BoxShape.circle)),
                  const SizedBox(width: 5),
                  Text('${_t(ar, en)} ${r.total(key)}',
                      style: TextStyle(fontSize: 11, color: AppColors.ink, fontWeight: FontWeight.w700)),
                ]),
              ),
          ]),
          if (r.frozen || r.openEscalations > 0 || r.managerId != null) ...[
            const SizedBox(height: 6),
            Row(children: [
              if (r.frozen)
                _flag(_t('مدير الحركة متعلّق: شغله عندك', 'Manager suspended: work comes to you'), AppColors.dangerDark),
              if (r.openEscalations > 0)
                _flag(_t('${r.openEscalations} تصعيد مستنيه', '${r.openEscalations} escalations waiting'), AppColors.warningDark),
              const Spacer(),
              if (r.managerId != null)
                TextButton(
                  onPressed: () => _openManager(r),
                  style: TextButton.styleFrom(visualDensity: VisualDensity.compact),
                  child: Text(_t('ملف المدير', 'Manager file'), style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w800)),
                ),
            ]),
          ],
        ]),
      ),
    );
  }

  Widget _flag(String text, Color color) => Padding(
        padding: const EdgeInsetsDirectional.only(end: 6),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
          decoration: BoxDecoration(color: color.withValues(alpha: 0.1), borderRadius: BorderRadius.circular(99)),
          child: Text(text, style: TextStyle(fontSize: 10.5, color: color, fontWeight: FontWeight.w800)),
        ),
      );
}
