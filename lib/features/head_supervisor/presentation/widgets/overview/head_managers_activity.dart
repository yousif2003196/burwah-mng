import 'dart:async';

import 'package:flutter/material.dart';

import 'package:barwah_app/core/di/injection_container.dart';
import 'package:barwah_app/core/network/json_read.dart';
import 'package:barwah_app/core/theme/app_colors.dart';
import 'package:barwah_app/core/widgets/ops_ui.dart';
import 'package:barwah_app/features/head_supervisor/data/datasources/head_supervisor_api_data_source.dart';
import 'package:barwah_app/features/head_supervisor/presentation/screens/head_manager_follow_screen.dart';
import 'package:barwah_app/features/head_supervisor/presentation/widgets/overview/overview_workflow_chart.dart';

/// نشاط مديرين الحركة في رئيسية المدير التنفيذي: رسم سير العمل آخر 7 أيام
/// ([HeadOverviewWorkflowChart]) للكل أو لمدير واحد، وتحته كارت لكل مدير حركة:
/// متصل ولا لأ، وقراراته هو، وقرارات مشرفينه بكل قسم، والتصعيدات المستنياه.
/// الضغط على الكارت بيفتح متابعته ([HeadManagerFollowScreen]). بتتحدث كل 30 ثانية.
class HeadManagersActivity extends StatefulWidget {
  const HeadManagersActivity({super.key, required this.days, required this.trends});

  final List<DateTime> days;
  final Map<String, List<int>> trends;

  @override
  State<HeadManagersActivity> createState() => _HeadManagersActivityState();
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

/// صف مدير حركة واحد من السيرفر (managerId فاضي = مشرفين من غير مدير).
extension _ManagerRow on Map<String, dynamic> {
  int? get managerId => intOrNull('managerId');
  String get key => managerId == null ? 'none' : 'tm:$managerId';
  List<int> series(String dept) => [for (final d in objs('trend')) d.integer(dept)];
  int total(String dept) => series(dept).fold(0, (a, b) => a + b);
  int get teamTotal => _depts.fold(0, (a, d) => a + total(d.$1));
  List<DateTime> get days => [for (final d in objs('trend')) DateTime.tryParse(d.str('date')) ?? DateTime.now()];
  Map<String, List<int>> get trends => {for (final (key, ar, _) in _depts) ar: series(key)};
}

class _HeadManagersActivityState extends State<HeadManagersActivity> {
  List<Map<String, dynamic>> _rows = const [];
  bool _loading = true;
  bool _failed = false;
  String _selected = 'all';
  Timer? _timer;

  @override
  void initState() {
    super.initState();
    _load();
    _timer = Timer.periodic(const Duration(seconds: 30), (_) {
      // من غير تحديث وهو فاتح صفحة تانية فوقها.
      if (ModalRoute.of(context)?.isCurrent ?? true) _load();
    });
  }

  @override
  void didUpdateWidget(covariant HeadManagersActivity oldWidget) {
    super.didUpdateWidget(oldWidget);
    // الشاشة اتحدثت: نجيب النشاط من جديد.
    if (!identical(oldWidget.trends, widget.trends)) _load();
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  Future<void> _load() async {
    if (!HeadSupervisorApiDataSource.canUse) {
      _loading = false;
      return;
    }
    try {
      final rows = await sl<HeadSupervisorApiDataSource>().getWorkflowByGovernorate();
      if (!mounted) return;
      setState(() {
        _rows = rows;
        _loading = false;
        _failed = false;
      });
    } catch (_) {
      // التحديث التلقائي بيسيب آخر بيانات ظاهرة؛ الخطأ بيظهر لو مفيش بيانات أصلًا.
      if (!mounted) return;
      setState(() {
        _loading = false;
        _failed = true;
      });
    }
  }

  String _label(Map<String, dynamic> r) =>
      r.managerId == null ? tr(context, 'مشرفين من غير مدير حركة', 'Supervisors without a manager') : r.str('managerName');

  /// «الكل» = مجموع المديرين (فيه المناديب)، ولو مش متاح فالرسم اللي جاي من الشاشة.
  (List<DateTime>, Map<String, List<int>>) _allSeries() {
    if (_rows.isEmpty || _rows.first.days.isEmpty) return (widget.days, widget.trends);
    final days = _rows.first.days;
    return (
      days,
      {
        for (final (key, ar, _) in _depts)
          ar: List<int>.generate(
              days.length,
              (i) => _rows.fold(0, (a, r) {
                    final s = r.series(key);
                    return a + (i < s.length ? s[i] : 0);
                  })),
      },
    );
  }

  Future<void> _open(Map<String, dynamic> r) async {
    final id = r.managerId;
    if (id == null) return;
    await pushPage<void>(context, HeadManagerFollowScreen(managerId: id, name: r.str('managerName')));
    if (mounted) _load();
  }

  @override
  Widget build(BuildContext context) {
    final selected = _rows.where((r) => r.key == _selected).firstOrNull;
    final all = _allSeries();
    final sorted = [..._rows]..sort((a, b) {
        // اللي عنده تصعيدات مستنياه الأول، وبعدين الأكتر نشاطًا، واللي من غير مدير في الآخر.
        if ((a.managerId == null) != (b.managerId == null)) return a.managerId == null ? 1 : -1;
        final byEsc = b.integer('openEscalations').compareTo(a.integer('openEscalations'));
        return byEsc != 0 ? byEsc : (b.teamTotal + b.integer('ownActions')).compareTo(a.teamTotal + a.integer('ownActions'));
      });
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      if (_rows.isNotEmpty)
        OpsChips(padding: const EdgeInsets.only(bottom: 8), chips: [
          OpsChipData(tr(context, 'كل مديرين الحركة', 'All managers'),
              selected: selected == null, onTap: () => setState(() => _selected = 'all')),
          for (final r in _rows)
            OpsChipData(_label(r), selected: _selected == r.key, onTap: () => setState(() => _selected = r.key)),
        ]),
      HeadOverviewWorkflowChart(days: selected?.days ?? all.$1, trends: selected?.trends ?? all.$2),
      const SizedBox(height: 12),
      OpsSectionTitle(tr(context, 'نشاط مديرين الحركة', "Traffic managers' activity"), padding: const EdgeInsets.only(bottom: 2)),
      Padding(
        padding: const EdgeInsets.only(bottom: 10),
        child: Text(
          tr(context, 'قرارات كل مدير ومشرفينه في آخر 7 أيام. اضغط على المدير تتابعه أول بأول.',
              "Each manager's and their team's decisions in the last 7 days. Tap a manager to follow them live."),
          style: TextStyle(fontSize: 11.5, color: AppColors.textSecondary, height: 1.4),
        ),
      ),
      if (_rows.isEmpty && _loading)
        const Padding(padding: EdgeInsets.all(24), child: Center(child: CircularProgressIndicator()))
      else if (_rows.isEmpty && _failed)
        OpsErrorView(message: tr(context, 'تعذر تحميل نشاط مديرين الحركة', "Could not load the managers' activity"), onRetry: _load)
      else if (_rows.isEmpty)
        OpsEmpty(text: tr(context, 'مفيش نشاط لمديرين الحركة لسه', 'No manager activity yet'), icon: Icons.insights_outlined)
      else
        for (final r in sorted) _card(r),
    ]);
  }

  Widget _card(Map<String, dynamic> r) {
    final manager = r.managerId != null;
    final online = r.flag('isOnline');
    final frozen = r.flag('isFrozen');
    final escalations = r.integer('openEscalations');
    final last = r.date('lastSeenAt') ?? r.date('lastActivityAt');
    return OpsCard(
      onTap: manager ? () => _open(r) : null,
      borderColor: frozen ? AppColors.dangerBorder : escalations > 0 ? AppColors.warningBorder : null,
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Row(children: [
          OpsAvatar(name: _label(r), size: 42, dot: !manager ? null : online ? AppColors.success : AppColors.textMuted),
          const SizedBox(width: 10),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(_label(r), style: TextStyle(fontSize: 14.5, fontWeight: FontWeight.w800, color: AppColors.ink)),
              Text(
                [
                  if (r.str('kindAr').isNotEmpty) r.str('kindAr'),
                  tr(context, '${r.integer('supervisorsCount')} مشرف', '${r.integer('supervisorsCount')} supervisors'),
                  if (r.str('governorate').isNotEmpty) r.str('governorate'),
                ].join(' · '),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(fontSize: 11.5, color: AppColors.textSecondary),
              ),
              if (manager)
                Text(
                  online
                      ? tr(context, 'متصل دلوقتي', 'Online now')
                      : last == null
                          ? tr(context, 'مفيش نشاط مسجّل', 'No recorded activity')
                          : tr(context, 'آخر ظهور ${ago(context, last)}', 'Last seen ${ago(context, last)}'),
                  style: TextStyle(fontSize: 11, color: online ? AppColors.success : AppColors.textMuted, fontWeight: FontWeight.w700),
                ),
            ]),
          ),
          if (manager) Icon(Icons.chevron_right, color: AppColors.textMuted),
        ]),
        const SizedBox(height: 10),
        Row(children: [
          if (manager) Expanded(child: OpsInfo(tr(context, 'قراراته هو', 'Own decisions'), '${r.integer('ownActions')}')),
          Expanded(child: OpsInfo(tr(context, 'قرارات المشرفين', "Team's decisions"), '${r.teamTotal}')),
          if (manager) Expanded(child: OpsInfo(tr(context, 'تصعيدات مستنياه', 'Open escalations'), '$escalations')),
        ]),
        const SizedBox(height: 8),
        Wrap(spacing: 6, runSpacing: 6, children: [
          if (frozen) OpsBadge(tr(context, 'متعلّق: شغله عندك', 'Suspended: work comes to you'), tone: OpsTone.danger),
          for (final (key, ar, en) in _depts)
            if (r.total(key) > 0)
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                decoration: BoxDecoration(color: _deptColor(key).withValues(alpha: 0.1), borderRadius: BorderRadius.circular(99)),
                child: Row(mainAxisSize: MainAxisSize.min, children: [
                  Container(width: 7, height: 7, decoration: BoxDecoration(color: _deptColor(key), shape: BoxShape.circle)),
                  const SizedBox(width: 5),
                  Text('${tr(context, ar, en)} ${r.total(key)}',
                      style: TextStyle(fontSize: 11, color: AppColors.ink, fontWeight: FontWeight.w700)),
                ]),
              ),
        ]),
      ]),
    );
  }
}
