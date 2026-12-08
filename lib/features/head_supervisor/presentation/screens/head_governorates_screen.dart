import 'package:flutter/material.dart';

import 'package:barwah_app/core/di/injection_container.dart';
import 'package:barwah_app/core/theme/app_colors.dart';
import 'package:barwah_app/features/head_supervisor/data/datasources/head_supervisor_api_data_source.dart';
import 'package:barwah_app/features/head_supervisor/presentation/screens/head_unassigned_supervisors_screen.dart';
import 'package:barwah_app/features/head_supervisor/presentation/utils/head_supervisor_text.dart';
import 'package:barwah_app/features/head_supervisor/presentation/widgets/traffic_managers/head_add_traffic_manager_sheet.dart';

/// خريطة التغطية عند المدير التنفيذي: الـ 27 محافظة، وكام مدينة فيها مشرفين
/// وكام لأ (لكل قسم)، والمدن اللي فيها نقص، ومديرين الحركة اللي ليهم مشرفين فيها.
/// مدير الحركة مش مربوط بمحافظة: التغطية بنطاق المشرفين نفسهم. المكان اللي مفيهوش
/// مشرف من قسم، شغل القسم ده فيه (إعلانات، مناديب، نزاعات) بيوصلك إنت توزّعه.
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
          title: Text(_t('التغطية بالمشرفين', 'Supervisor coverage')),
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
                text: _t('تعذر تحميل التغطية من السيرفر.', 'Could not load coverage.'),
                action: TextButton(onPressed: _reload, child: Text(_t('حاول تاني', 'Retry'))),
              );
            }
            final data = snap.data ?? const {};
            final all = [for (final i in (data['items'] as List? ?? const [])) if (i is Map) Map<String, dynamic>.from(i)];
            final items = all.where((g) {
              final c = g['coverage'];
              return switch (_filter) {
                'attention' => c != 'full',
                'none' => c == 'none',
                'partial' => c == 'partial',
                'full' => c == 'full',
                _ => true,
              };
            }).toList()
              // الأولوية: اللي فيها شغل أكتر ومغطّية أقل.
              ..sort((a, b) {
                int rank(Map g) => switch (g['coverage']) { 'none' => 0, 'partial' => 1, _ => 2 };
                final r = rank(a).compareTo(rank(b));
                if (r != 0) return r;
                return _load(b).compareTo(_load(a));
              });
            final orphaned = _int(data['orphanedSupervisors']);
            final noGov = _int(data['supervisorsWithoutGovernorate']);
            final citiesTotal = _int(data['citiesTotal']);
            return RefreshIndicator(
              onRefresh: _reload,
              child: ListView(
                physics: const AlwaysScrollableScrollPhysics(),
                padding: const EdgeInsets.fromLTRB(16, 14, 16, 32),
                children: [
                  Row(children: [
                    _Stat(label: _t('متغطية بالكامل', 'Fully covered'), value: _int(data['fullyCovered']), color: AppColors.successDark),
                    const SizedBox(width: 8),
                    _Stat(label: _t('متغطية جزئيًا', 'Partly covered'), value: _int(data['partlyCovered']), color: AppColors.warningDark),
                    const SizedBox(width: 8),
                    _Stat(label: _t('مفيهاش مشرفين', 'Not covered'), value: _int(data['uncovered']), color: AppColors.dangerDark),
                  ]),
                  const SizedBox(height: 8),
                  Text(
                    _t('${_int(data['citiesCovered'])} من $citiesTotal مدينة فيها مشرف · ${_int(data['citiesFullyCovered'])} فيها مشرف من كل قسم',
                        '${_int(data['citiesCovered'])} of $citiesTotal cities have a supervisor · ${_int(data['citiesFullyCovered'])} have every department'),
                    style: TextStyle(fontSize: 12.5, color: AppColors.textSecondary, fontWeight: FontWeight.w700),
                  ),
                  const SizedBox(height: 12),
                  _Info(
                    text: _t(
                      'مدير الحركة مش مربوط بمحافظة: التغطية هنا بنطاق المشرفين نفسهم. المكان اللي مفيهوش مشرف من قسم، إعلاناته ومناديبه ونزاعاته بتوصلك إنت توزّعها على مشرفين القسم.',
                      'Traffic managers are not tied to governorates: coverage comes from the supervisors\' own areas. Where a department has no supervisor, its ads, couriers and disputes come to you to distribute.',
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
                                  if (orphaned > 0) _t('$orphaned مشرف من غير مدير حركة شغال', '$orphaned supervisors without an active traffic manager'),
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
                      ('attention', _t('فيها نقص', 'Has gaps'), all.where((g) => g['coverage'] != 'full').length),
                      ('none', _t('مفيهاش مشرفين', 'Not covered'), _int(data['uncovered'])),
                      ('partial', _t('جزئي', 'Partial'), _int(data['partlyCovered'])),
                      ('full', _t('كاملة', 'Full'), _int(data['fullyCovered'])),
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
                      text: _t('مفيش محافظات هنا. كل المدن فيها مشرفين من كل الأقسام.', 'Nothing here. Every city has supervisors of every department.'),
                    )
                  else
                    for (final g in items) _GovernorateCard(row: g, onOpenUnassigned: _openUnassigned),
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

/// يتحط فوق قايمة مديرين الحركة: كام محافظة فيها أماكن مفيهاش مشرفين.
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
        int n(String k) => _HeadGovernoratesScreenState._int(snap.data?[k]);
        final none = n('uncovered');
        final partial = n('partlyCovered');
        final attention = none + partial;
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
                            ? t('$none محافظة مفيهاش مشرفين${partial > 0 ? ' · $partial متغطية جزئيًا' : ''}',
                                '$none governorates not covered${partial > 0 ? ' · $partial partly covered' : ''}')
                            : t('كل المدن فيها مشرفين من كل الأقسام', 'Every city has supervisors of every department'),
                        style: TextStyle(fontWeight: FontWeight.w900, color: AppColors.ink),
                      ),
                      Text(
                          t('${n('citiesCovered')} من ${n('citiesTotal')} مدينة فيها مشرف · شغل الباقي بيوصلك · اضغط للتفاصيل',
                              '${n('citiesCovered')} of ${n('citiesTotal')} cities covered · the rest comes to you · tap for details'),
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

String _typeLabel(String Function(String, String) t, String type) => switch (type) {
      'merchants' => t('التجار', 'Merchants'),
      'products' => t('المنتجات', 'Products'),
      'used' => t('المستعمل ووصلني', 'Used & Wasalny'),
      'services' => t('الخدمات', 'Services'),
      'couriers' => t('المناديب', 'Couriers'),
      _ => type,
    };

class _GovernorateCard extends StatelessWidget {
  const _GovernorateCard({required this.row, required this.onOpenUnassigned});

  final Map<String, dynamic> row;
  final VoidCallback onOpenUnassigned;

  @override
  Widget build(BuildContext context) {
    String t(String ar, String en) => headSupervisorText(context, arabic: ar, english: en);
    int n(String k) => _HeadGovernoratesScreenState._int(row[k]);
    final arabic = Directionality.of(context) == TextDirection.rtl;
    final name = '${(arabic ? row['ar'] : row['en']) ?? row['ar'] ?? ''}';
    final coverage = row['coverage'];
    final total = n('citiesTotal');
    final covered = n('citiesCovered');
    final (badge, bg, fg) = switch (coverage) {
      'full' => (t('متغطية بالكامل', 'Fully covered'), AppColors.successLight, AppColors.successDark),
      'partial' => (t('متغطية جزئيًا · $covered/$total مدينة', 'Partly covered · $covered/$total cities'), AppColors.warningLight, AppColors.warningDark),
      _ => (t('مفيهاش مشرفين · شغلها عندك', 'Not covered · its work is yours'), AppColors.dangerLight, AppColors.dangerDark),
    };
    final byType = row['coveredByType'] is Map ? Map<String, dynamic>.from(row['coveredByType'] as Map) : const <String, dynamic>{};
    final gaps = [for (final g in (row['gaps'] as List? ?? const [])) if (g is Map) Map<String, dynamic>.from(g)];
    final managers = [for (final m in (row['managers'] as List? ?? const [])) if (m is Map) Map<String, dynamic>.from(m)];
    final unassigned = n('unassignedSupervisors');
    final facts = [
      t('${n('supervisors')} مشرف', '${n('supervisors')} supervisors'),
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
          // كام مدينة فيها مشرف من كل قسم.
          Wrap(spacing: 6, runSpacing: 6, children: [
            for (final type in const ['merchants', 'products', 'used', 'services', 'couriers'])
              Builder(builder: (context) {
                final c = _HeadGovernoratesScreenState._int(byType[type]);
                final ok = total > 0 && c == total;
                final zero = c == 0;
                return Container(
                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                  decoration: BoxDecoration(
                    color: ok ? AppColors.successLight : zero ? AppColors.dangerLight : AppColors.warningLight,
                    borderRadius: BorderRadius.circular(999),
                  ),
                  child: Text('${_typeLabel(t, type)} $c/$total',
                      style: TextStyle(
                        fontSize: 11.5,
                        fontWeight: FontWeight.w800,
                        color: ok ? AppColors.successDark : zero ? AppColors.dangerDark : AppColors.warningDark,
                      )),
                );
              }),
          ]),
          const SizedBox(height: 8),
          Text(facts.join(' · '), style: TextStyle(fontSize: 12.5, color: AppColors.textSecondary, height: 1.5)),
          if (managers.isNotEmpty) ...[
            const SizedBox(height: 4),
            Text(
              t('مديرين الحركة هنا: ', 'Traffic managers here: ') +
                  managers
                      .map((m) => '${m['name'] ?? ''} (${_HeadGovernoratesScreenState._int(m['supervisors'])})'
                          '${m['isFrozen'] == true ? t(' · متعلّق', ' · suspended') : ''}')
                      .join('، '),
              style: TextStyle(fontSize: 12.5, color: AppColors.ink, fontWeight: FontWeight.w700, height: 1.5),
            ),
          ],
          if (unassigned > 0) ...[
            const SizedBox(height: 6),
            Text(
              t('$unassigned مشرف من غير مدير حركة شغال أو لسه ما اتحددتش مدنه', '$unassigned supervisors without an active manager or cities'),
              style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w800, color: AppColors.warningDark),
            ),
          ],
          if (gaps.isNotEmpty)
            Theme(
              data: Theme.of(context).copyWith(dividerColor: Colors.transparent),
              child: ExpansionTile(
                tilePadding: EdgeInsets.zero,
                childrenPadding: const EdgeInsets.only(bottom: 4),
                dense: true,
                title: Text(t('${gaps.length} مدينة فيها نقص', '${gaps.length} cities with gaps'),
                    style: TextStyle(fontSize: 13, fontWeight: FontWeight.w800, color: AppColors.ink)),
                children: [
                  for (final g in gaps)
                    Padding(
                      padding: const EdgeInsets.symmetric(vertical: 3),
                      child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                        SizedBox(
                          width: 110,
                          child: Text('${(arabic ? g['name'] : g['nameEn']) ?? g['name'] ?? ''}',
                              style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w700, color: AppColors.ink)),
                        ),
                        Expanded(
                          child: Text(
                            (g['missing'] as List? ?? const []).length == 5
                                ? t('مفيهاش أي مشرف', 'No supervisor at all')
                                : t('ناقص: ', 'Missing: ') +
                                    [for (final m in (g['missing'] as List? ?? const [])) _typeLabel(t, '$m')].join('، '),
                            style: TextStyle(fontSize: 12, color: AppColors.textSecondary),
                          ),
                        ),
                      ]),
                    ),
                ],
              ),
            ),
          if (unassigned > 0) ...[
            const SizedBox(height: 6),
            OutlinedButton.icon(
              onPressed: onOpenUnassigned,
              icon: const Icon(Icons.swap_horiz, size: 18),
              label: Text(t('توزيع المشرفين', 'Assign supervisors')),
            ),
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
