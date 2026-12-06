import 'package:flutter/material.dart';

import 'package:barwah_app/core/di/injection_container.dart';
import 'package:barwah_app/core/theme/app_colors.dart';
import 'package:barwah_app/features/head_supervisor/data/datasources/head_supervisor_api_data_source.dart';
import 'package:barwah_app/features/head_supervisor/presentation/screens/head_unassigned_supervisors_screen.dart';
import 'package:barwah_app/features/head_supervisor/presentation/utils/head_supervisor_text.dart';
import 'package:barwah_app/features/head_supervisor/presentation/widgets/traffic_managers/head_add_traffic_manager_sheet.dart';

/// المحافظات عند المدير التنفيذي: الـ 27 محافظة وحالة مدير الحركة في كل واحدة
/// (شغال / متعلّق / مفيش). المحافظة اللي مفيهاش مدير حركة شغال كل حاجتها
/// (المشرفين، طلبات المناديب، النزاعات) بتطلع للمدير التنفيذي، فبتظهر هنا الأول.
/// بترجع `true` لو اتضاف مدير حركة أو اتوزّع مشرفين (عشان القايمة اللي قبلها تتحدّث).
class HeadGovernoratesScreen extends StatefulWidget {
  const HeadGovernoratesScreen({super.key});

  @override
  State<HeadGovernoratesScreen> createState() => _HeadGovernoratesScreenState();
}

class _HeadGovernoratesScreenState extends State<HeadGovernoratesScreen> {
  late Future<Map<String, dynamic>> _data;
  String _filter = 'attention';
  bool _changed = false;

  HeadSupervisorApiDataSource get _api => sl<HeadSupervisorApiDataSource>();

  @override
  void initState() {
    super.initState();
    _data = _api.getGovernoratesOverview();
  }

  String _t(String ar, String en) => headSupervisorText(context, arabic: ar, english: en);

  Future<void> _reload() async {
    setState(() => _data = _api.getGovernoratesOverview());
    await _data.catchError((_) => <String, dynamic>{});
  }

  Future<void> _addManager() async {
    final message = await showAddTrafficManagerSheet(context);
    if (!mounted || message == null) return;
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(message)));
    _changed = true;
    await _reload();
  }

  Future<void> _openUnassigned() async {
    final assigned = await Navigator.of(context).push<bool>(
      MaterialPageRoute(builder: (_) => const HeadUnassignedSupervisorsScreen()),
    );
    if (!mounted) return;
    if (assigned == true) _changed = true;
    await _reload();
  }

  @override
  Widget build(BuildContext context) {
    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) Navigator.of(context).pop(_changed);
      },
      child: Scaffold(
        backgroundColor: AppColors.scaffold,
        appBar: AppBar(
          title: Text(_t('المحافظات ومديرين الحركة', 'Governorates & traffic managers')),
          actions: [
            IconButton(
              tooltip: _t('إضافة مدير حركة', 'Add traffic manager'),
              icon: const Icon(Icons.person_add_alt_1_outlined),
              onPressed: _addManager,
            ),
          ],
        ),
        body: FutureBuilder<Map<String, dynamic>>(
          future: _data,
          builder: (context, snap) {
            if (snap.connectionState != ConnectionState.done) {
              return const Center(child: CircularProgressIndicator());
            }
            if (snap.hasError) {
              return _Message(
                icon: Icons.cloud_off_outlined,
                text: _t('تعذر تحميل المحافظات من السيرفر.', 'Could not load governorates.'),
                action: TextButton(onPressed: _reload, child: Text(_t('حاول تاني', 'Retry'))),
              );
            }
            final data = snap.data ?? const {};
            final all = [for (final i in (data['items'] as List? ?? const [])) if (i is Map) Map<String, dynamic>.from(i)];
            final items = all.where((g) {
              final s = g['managerStatus'];
              return switch (_filter) {
                'attention' => s != 'active',
                'none' => s == 'none',
                'suspended' => s == 'suspended',
                'active' => s == 'active',
                _ => true,
              };
            }).toList()
              // الأولوية: اللي فيها شغل أكتر من غير مدير.
              ..sort((a, b) {
                int rank(Map g) => g['managerStatus'] == 'active' ? 1 : 0;
                final r = rank(a).compareTo(rank(b));
                if (r != 0) return r;
                return _load(b).compareTo(_load(a));
              });
            final orphaned = _int(data['orphanedSupervisors']);
            final noGov = _int(data['supervisorsWithoutGovernorate']);
            return RefreshIndicator(
              onRefresh: _reload,
              child: ListView(
                physics: const AlwaysScrollableScrollPhysics(),
                padding: const EdgeInsets.fromLTRB(16, 14, 16, 32),
                children: [
                  Row(children: [
                    _Stat(label: _t('عندها مدير', 'With manager'), value: _int(data['withManager']), color: AppColors.successDark),
                    const SizedBox(width: 8),
                    _Stat(label: _t('من غير مدير', 'No manager'), value: _int(data['withoutManager']), color: AppColors.dangerDark),
                    const SizedBox(width: 8),
                    _Stat(label: _t('مديرها متعلّق', 'Suspended'), value: _int(data['suspended']), color: AppColors.warningDark),
                  ]),
                  const SizedBox(height: 12),
                  _Info(
                    text: _t(
                      'المحافظة اللي مفيهاش مدير حركة شغال: مشرفينها، وطلبات المناديب اللي ملهمش مشرف، والنزاعات بتاعتها بتوصلك إنت لحد ما تضيف لها مدير حركة.',
                      'A governorate without an active traffic manager sends its supervisors, unsupervised courier applications and disputes to you until you add a manager.',
                    ),
                  ),
                  if (orphaned + noGov > 0) ...[
                    const SizedBox(height: 10),
                    Material(
                      color: AppColors.warningLight,
                      borderRadius: BorderRadius.circular(16),
                      child: InkWell(
                        borderRadius: BorderRadius.circular(16),
                        onTap: _openUnassigned,
                        child: Padding(
                          padding: const EdgeInsets.all(12),
                          child: Row(children: [
                            Icon(Icons.group_off_outlined, color: AppColors.warningDark),
                            const SizedBox(width: 10),
                            Expanded(
                              child: Text(
                                [
                                  if (orphaned > 0) _t('$orphaned مشرف مديرهم اتحذف أو اتعلّق', '$orphaned supervisors whose manager is gone or suspended'),
                                  if (noGov > 0) _t('$noGov مشرف من غير محافظة', '$noGov supervisors without a governorate'),
                                ].join(' · '),
                                style: TextStyle(fontWeight: FontWeight.w800, color: AppColors.ink),
                              ),
                            ),
                            Icon(Icons.chevron_left, color: AppColors.warningDark),
                          ]),
                        ),
                      ),
                    ),
                  ],
                  const SizedBox(height: 12),
                  Wrap(spacing: 8, runSpacing: 8, children: [
                    for (final f in [
                      ('attention', _t('محتاجة مدير', 'Need a manager'), all.where((g) => g['managerStatus'] != 'active').length),
                      ('none', _t('من غير مدير', 'No manager'), _int(data['withoutManager'])),
                      ('suspended', _t('مديرها متعلّق', 'Suspended'), _int(data['suspended'])),
                      ('active', _t('عندها مدير', 'With manager'), _int(data['withManager'])),
                      ('all', _t('الكل', 'All'), all.length),
                    ])
                      ChoiceChip(
                        label: Text('${f.$2} · ${f.$3}'),
                        selected: _filter == f.$1,
                        onSelected: (_) => setState(() => _filter = f.$1),
                        selectedColor: AppColors.primaryDark,
                        labelStyle: TextStyle(
                          color: _filter == f.$1 ? Colors.white : AppColors.ink,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                  ]),
                  const SizedBox(height: 12),
                  if (items.isEmpty)
                    _Message(
                      icon: Icons.verified_outlined,
                      text: _t('مفيش محافظات هنا. كل المحافظات ليها مدير حركة شغال.', 'Nothing here. Every governorate has an active manager.'),
                    )
                  else
                    for (final g in items)
                      _GovernorateCard(row: g, onAddManager: _addManager, onOpenUnassigned: _openUnassigned),
                ],
              ),
            );
          },
        ),
      ),
    );
  }

  static int _load(Map g) =>
      _int(g['supervisors']) + _int(g['couriers']) + _int(g['merchants']) + _int(g['ordersLast7Days']);

  static int _int(Object? v) => v is int ? v : v is num ? v.toInt() : int.tryParse('${v ?? ''}') ?? 0;
}

/// يتحط فوق قايمة مديرين الحركة: عدد المحافظات اللي مفيهاش مدير حركة شغال.
class HeadGovernoratesBanner extends StatefulWidget {
  const HeadGovernoratesBanner({super.key, this.onChanged});

  final VoidCallback? onChanged;

  @override
  State<HeadGovernoratesBanner> createState() => _HeadGovernoratesBannerState();
}

class _HeadGovernoratesBannerState extends State<HeadGovernoratesBanner> {
  late Future<Map<String, dynamic>> _data;

  @override
  void initState() {
    super.initState();
    _data = sl<HeadSupervisorApiDataSource>().getGovernoratesOverview();
  }

  Future<void> _open() async {
    final changed = await Navigator.of(context).push<bool>(
      MaterialPageRoute(builder: (_) => const HeadGovernoratesScreen()),
    );
    if (!mounted) return;
    setState(() => _data = sl<HeadSupervisorApiDataSource>().getGovernoratesOverview());
    if (changed == true) widget.onChanged?.call();
  }

  @override
  Widget build(BuildContext context) {
    String t(String ar, String en) => headSupervisorText(context, arabic: ar, english: en);
    return FutureBuilder<Map<String, dynamic>>(
      future: _data,
      builder: (context, snap) {
        if (!snap.hasData) return const SizedBox.shrink();
        final none = _HeadGovernoratesScreenState._int(snap.data?['withoutManager']);
        final suspended = _HeadGovernoratesScreenState._int(snap.data?['suspended']);
        final attention = none + suspended;
        final color = attention > 0 ? AppColors.dangerLight : AppColors.infoLight;
        final fg = attention > 0 ? AppColors.dangerDark : AppColors.infoDark;
        return Padding(
          padding: const EdgeInsets.only(bottom: 12),
          child: Material(
            color: color,
            borderRadius: BorderRadius.circular(18),
            child: InkWell(
              borderRadius: BorderRadius.circular(18),
              onTap: _open,
              child: Padding(
                padding: const EdgeInsets.all(14),
                child: Row(children: [
                  Icon(Icons.map_outlined, color: fg),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Text(
                        attention > 0
                            ? t('$none محافظة من غير مدير حركة${suspended > 0 ? ' · $suspended مديرها متعلّق' : ''}',
                                '$none governorates without a manager${suspended > 0 ? ' · $suspended suspended' : ''}')
                            : t('كل المحافظات ليها مدير حركة', 'Every governorate has a manager'),
                        style: TextStyle(fontWeight: FontWeight.w900, color: AppColors.ink),
                      ),
                      Text(t('شغلها بيوصلك لحد ما تضيف لها مدير · اضغط للتفاصيل', 'Their work comes to you until you add a manager · tap for details'),
                          style: TextStyle(fontSize: 12, color: AppColors.textSecondary)),
                    ]),
                  ),
                  Icon(Icons.chevron_left, color: fg),
                ]),
              ),
            ),
          ),
        );
      },
    );
  }
}

class _GovernorateCard extends StatelessWidget {
  const _GovernorateCard({required this.row, required this.onAddManager, required this.onOpenUnassigned});

  final Map<String, dynamic> row;
  final VoidCallback onAddManager;
  final VoidCallback onOpenUnassigned;

  @override
  Widget build(BuildContext context) {
    String t(String ar, String en) => headSupervisorText(context, arabic: ar, english: en);
    int n(String k) => _HeadGovernoratesScreenState._int(row[k]);
    final arabic = Directionality.of(context) == TextDirection.rtl;
    final name = '${(arabic ? row['ar'] : row['en']) ?? row['ar'] ?? ''}';
    final status = row['managerStatus'];
    final manager = '${row['managerName'] ?? ''}';
    final (badge, bg, fg) = switch (status) {
      'active' => (t('مدير الحركة: $manager', 'Manager: $manager'), AppColors.successLight, AppColors.successDark),
      'suspended' => (t('مديرها ($manager) متعلّق', 'Manager ($manager) suspended'), AppColors.warningLight, AppColors.warningDark),
      _ => (t('من غير مدير حركة · شغلها عندك', 'No manager · its work is yours'), AppColors.dangerLight, AppColors.dangerDark),
    };
    final unassigned = n('unassignedSupervisors');
    final facts = [
      t('${n('supervisors')} مشرف', '${n('supervisors')} supervisors'),
      if (n('couriersSupervisors') > 0) t('${n('couriersSupervisors')} مشرف مناديب', '${n('couriersSupervisors')} courier sups'),
      t('${n('couriers')} مندوب', '${n('couriers')} couriers'),
      if (n('couriersWithoutCity') > 0) t('${n('couriersWithoutCity')} مندوب من غير مدينة', '${n('couriersWithoutCity')} couriers without a city'),
      t('${n('merchants')} تاجر', '${n('merchants')} merchants'),
      t('${n('ordersLast7Days')} طلب آخر 7 أيام', '${n('ordersLast7Days')} orders · 7 days'),
    ];
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Container(
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: AppColors.surface,
          borderRadius: BorderRadius.circular(18),
          border: Border.all(color: AppColors.cardBorder),
        ),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Row(children: [
            Expanded(
              child: Text(name, style: TextStyle(fontSize: 16, fontWeight: FontWeight.w900, color: AppColors.ink)),
            ),
            Flexible(
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                decoration: BoxDecoration(color: bg, borderRadius: BorderRadius.circular(999)),
                child: Text(badge,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(fontSize: 12, fontWeight: FontWeight.w800, color: fg)),
              ),
            ),
          ]),
          const SizedBox(height: 8),
          Text(facts.join(' · '), style: TextStyle(fontSize: 12.5, color: AppColors.textSecondary, height: 1.5)),
          if (unassigned > 0) ...[
            const SizedBox(height: 6),
            Text(
              t('$unassigned مشرف مش موزّع أو مديره مش شغال', '$unassigned supervisors not assigned or without an active manager'),
              style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w800, color: AppColors.warningDark),
            ),
          ],
          if (status != 'active' || unassigned > 0) ...[
            const SizedBox(height: 10),
            Wrap(spacing: 8, runSpacing: 8, children: [
              if (status == 'none')
                FilledButton.tonalIcon(
                  onPressed: onAddManager,
                  icon: const Icon(Icons.person_add_alt_1_outlined, size: 18),
                  label: Text(t('إضافة مدير حركة', 'Add manager')),
                ),
              if (unassigned > 0 || status == 'suspended')
                OutlinedButton.icon(
                  onPressed: onOpenUnassigned,
                  icon: const Icon(Icons.swap_horiz, size: 18),
                  label: Text(t('توزيع المشرفين', 'Assign supervisors')),
                ),
            ]),
          ],
        ]),
      ),
    );
  }
}

class _Stat extends StatelessWidget {
  const _Stat({required this.label, required this.value, required this.color});

  final String label;
  final int value;
  final Color color;

  @override
  Widget build(BuildContext context) => Expanded(
        child: Container(
          padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 10),
          decoration: BoxDecoration(
            color: AppColors.surface,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: AppColors.cardBorder),
          ),
          child: Column(children: [
            Text('$value', style: TextStyle(fontSize: 20, fontWeight: FontWeight.w900, color: color)),
            const SizedBox(height: 2),
            Text(label, textAlign: TextAlign.center, style: TextStyle(fontSize: 12, color: AppColors.textSecondary)),
          ]),
        ),
      );
}

class _Info extends StatelessWidget {
  const _Info({required this.text});

  final String text;

  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          color: AppColors.infoLight,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: AppColors.infoBorder),
        ),
        child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Icon(Icons.info_outline, size: 18, color: AppColors.infoDark),
          const SizedBox(width: 8),
          Expanded(child: Text(text, style: TextStyle(fontSize: 12.5, color: AppColors.ink, height: 1.5))),
        ]),
      );
}

class _Message extends StatelessWidget {
  const _Message({required this.icon, required this.text, this.action});

  final IconData icon;
  final String text;
  final Widget? action;

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.symmetric(vertical: 40, horizontal: 24),
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          Icon(icon, size: 40, color: AppColors.textMuted),
          const SizedBox(height: 10),
          Text(text, textAlign: TextAlign.center, style: TextStyle(color: AppColors.textSecondary)),
          if (action != null) ...[const SizedBox(height: 8), action!],
        ]),
      );
}
