import 'package:flutter/material.dart';

import 'package:barwah_app/core/widgets/supervisor_areas_view.dart';
import 'package:barwah_app/core/di/injection_container.dart';
import 'package:barwah_app/core/theme/app_colors.dart';
import 'package:barwah_app/features/head_supervisor/data/datasources/head_supervisor_api_data_source.dart';
import 'package:barwah_app/features/head_supervisor/domain/entities/head_supervisor_record.dart';
import 'package:barwah_app/features/head_supervisor/presentation/utils/head_supervisor_text.dart';
import 'package:barwah_app/features/head_supervisor/presentation/screens/tm_kinds/head_tm_setup_screen.dart';

/// ملف مدير الحركة عند المدير التنفيذي: بياناته، والإجراءات عليه (من [onOpenRecord])،
/// ومشرفينه **عرض بس** (القرار 1: مفيش إجراء مباشر من المدير التنفيذي على مشرف).
class HeadTrafficManagerScreen extends StatefulWidget {
  const HeadTrafficManagerScreen({
    super.key,
    required this.manager,
    required this.onOpenRecord,
  });

  final HeadSupervisorRecord manager;

  /// يفتح السجل الرقابي وإجراءات مدير الحركة (تعليق، كلمة مرور، رسالة، حذف).
  final VoidCallback onOpenRecord;

  @override
  State<HeadTrafficManagerScreen> createState() => _HeadTrafficManagerScreenState();
}

class _HeadTrafficManagerScreenState extends State<HeadTrafficManagerScreen> {
  late Future<List<Map<String, dynamic>>> _supervisors;
  String _type = 'all';

  int? get _id => HeadSupervisorApiDataSource.numberFrom(widget.manager.id);

  @override
  void initState() {
    super.initState();
    _supervisors = _load();
  }

  Future<List<Map<String, dynamic>>> _load() async {
    final id = _id;
    if (id == null || !HeadSupervisorApiDataSource.canUse) return const [];
    return sl<HeadSupervisorApiDataSource>().getTrafficManagerSupervisors(id);
  }

  String _t(String ar, String en) => headSupervisorText(context, arabic: ar, english: en);

  @override
  Widget build(BuildContext context) {
    final m = widget.manager;
    return Scaffold(
      backgroundColor: AppColors.scaffold,
      appBar: AppBar(
        title: Text(_t('مدير الحركة', 'Traffic manager'),
            style: TextStyle(color: AppColors.ink, fontWeight: FontWeight.bold, fontSize: 18)),
        backgroundColor: AppColors.surface,
        foregroundColor: AppColors.ink,
        elevation: 0,
        centerTitle: true,
      ),
      body: RefreshIndicator(
        onRefresh: () async {
          setState(() => _supervisors = _load());
          await _supervisors;
        },
        child: ListView(
          physics: const AlwaysScrollableScrollPhysics(),
          padding: const EdgeInsets.fromLTRB(16, 14, 16, 24),
          children: [
            Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: AppColors.surface,
                borderRadius: BorderRadius.circular(20),
                border: Border.all(color: AppColors.cardBorder),
              ),
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Row(children: [
                  CircleAvatar(
                    radius: 24,
                    backgroundColor: m.color,
                    child: Text(m.avatar, style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w800)),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Text(m.name, style: TextStyle(fontSize: 17, fontWeight: FontWeight.w900, color: AppColors.ink)),
                      Text('${_t('مدير حركة', 'Traffic manager')} · ${m.area}',
                          style: TextStyle(fontSize: 12.5, color: AppColors.textSecondary)),
                    ]),
                  ),
                  if (m.suspended)
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                      decoration: BoxDecoration(color: AppColors.warningLight, borderRadius: BorderRadius.circular(10)),
                      child: Text(_t('معلّق', 'Suspended'),
                          style: TextStyle(fontSize: 11, fontWeight: FontWeight.w800, color: AppColors.warningDark)),
                    ),
                ]),
                const SizedBox(height: 10),
                Text(m.metric, style: TextStyle(fontSize: 13, color: AppColors.textPrimary, fontWeight: FontWeight.w600)),
                if (m.score.isNotEmpty)
                  Text(m.score, style: TextStyle(fontSize: 12, color: AppColors.textSecondary)),
                if (m.email.isNotEmpty || m.phone.isNotEmpty)
                  Padding(
                    padding: const EdgeInsets.only(top: 6),
                    child: Text([m.email, m.phone].where((e) => e.isNotEmpty).join(' · '),
                        style: TextStyle(fontSize: 12, color: AppColors.textSecondary)),
                  ),
                const SizedBox(height: 12),
                // نوع مدير الحركة (تجار / تشغيلي / عام) ونطاقه، وحسابات المشرفين اللي تحته.
                if (_id != null)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 8),
                    child: SizedBox(
                      width: double.infinity,
                      height: 46,
                      child: OutlinedButton.icon(
                        onPressed: () async {
                          await Navigator.of(context).push(MaterialPageRoute<void>(
                            builder: (_) => HeadTmSetupScreen(managerId: _id!),
                          ));
                          if (mounted) setState(() => _supervisors = _load());
                        },
                        icon: const Icon(Icons.badge_outlined, size: 20),
                        label: Text(_t('النوع والنطاق وحسابات المشرفين', 'Kind, area and supervisor accounts'),
                            style: const TextStyle(fontWeight: FontWeight.w800)),
                        style: OutlinedButton.styleFrom(
                          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                        ),
                      ),
                    ),
                  ),
                SizedBox(
                  width: double.infinity,
                  height: 46,
                  child: FilledButton.icon(
                    onPressed: widget.onOpenRecord,
                    icon: const Icon(Icons.manage_accounts_outlined, size: 20),
                    label: Text(_t('السجل الرقابي والإجراءات', 'Audit log and actions'),
                        style: const TextStyle(fontWeight: FontWeight.w800)),
                    style: FilledButton.styleFrom(
                      backgroundColor: AppColors.primaryDark,
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                    ),
                  ),
                ),
              ]),
            ),
            const SizedBox(height: 16),
            Row(children: [
              Expanded(
                child: Text(_t('مشرفينه', 'Their supervisors'),
                    style: TextStyle(fontSize: 16, fontWeight: FontWeight.w900, color: AppColors.ink)),
              ),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                decoration: BoxDecoration(color: AppColors.infoLight, borderRadius: BorderRadius.circular(10)),
                child: Text(_t('عرض بس', 'View only'),
                    style: TextStyle(fontSize: 11, fontWeight: FontWeight.w800, color: AppColors.infoDark)),
              ),
            ]),
            const SizedBox(height: 4),
            Text(_t('تقدر تتحكم في أي مشرف منهم مباشرة من تبويب «مشرفين الأقسام» أو «مشرفين المناديب»، ومدير الحركة بيتبلّغ بإجراءك.',
                'You can act on any of them directly from the «Department supervisors» or «Couriers supervisors» tab; the manager is notified.'),
                style: TextStyle(fontSize: 12, color: AppColors.textSecondary)),
            const SizedBox(height: 10),
            FutureBuilder<List<Map<String, dynamic>>>(
              future: _supervisors,
              builder: (context, snap) {
                if (snap.hasError) {
                  return Center(
                    child: TextButton.icon(
                      onPressed: () => setState(() => _supervisors = _load()),
                      icon: const Icon(Icons.refresh),
                      label: Text(_t('تعذر تحميل المشرفين، إعادة المحاولة', 'Could not load supervisors, retry')),
                    ),
                  );
                }
                if (!snap.hasData) {
                  return const Padding(padding: EdgeInsets.all(24), child: Center(child: CircularProgressIndicator()));
                }
                final all = snap.data!;
                final types = <String, String>{
                  for (final s in all) '${s['type'] ?? ''}': '${s['typeAr'] ?? s['type'] ?? ''}',
                };
                final shown = _type == 'all' ? all : all.where((s) => '${s['type']}' == _type).toList();
                return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                  if (types.length > 1)
                    SingleChildScrollView(
                      scrollDirection: Axis.horizontal,
                      child: Row(children: [
                        _chip('all', '${_t('الكل', 'All')} (${all.length})'),
                        for (final e in types.entries)
                          _chip(e.key, '${e.value} (${all.where((s) => '${s['type']}' == e.key).length})'),
                      ]),
                    ),
                  const SizedBox(height: 8),
                  if (shown.isEmpty)
                    Padding(
                      padding: const EdgeInsets.symmetric(vertical: 28),
                      child: Text(_t('مفيش مشرفين تحت مدير الحركة ده لسه.', 'No supervisors under this traffic manager yet.'),
                          textAlign: TextAlign.center, style: TextStyle(color: AppColors.textSecondary)),
                    ),
                  for (final s in shown) _SupervisorRow(row: s),
                ]);
              },
            ),
          ],
        ),
      ),
    );
  }

  Widget _chip(String key, String label) => Padding(
        padding: const EdgeInsetsDirectional.only(end: 6),
        child: ChoiceChip(
          label: Text(label, style: const TextStyle(fontSize: 12)),
          selected: _type == key,
          onSelected: (_) => setState(() => _type = key),
        ),
      );
}

class _SupervisorRow extends StatelessWidget {
  const _SupervisorRow({required this.row});

  final Map<String, dynamic> row;

  @override
  Widget build(BuildContext context) {
    String t(String ar, String en) => headSupervisorText(context, arabic: ar, english: en);
    final frozen = row['isFrozen'] == true;
    final online = row['isOnline'] == true;
    final distributed = row['isDistributed'] != false;
    final cities = (row['cities'] is List ? (row['cities'] as List) : const []).whereType<String>().toList();
    final (label, fg, bg) = frozen
        ? (t('معلّق', 'Suspended'), AppColors.warningDark, AppColors.warningLight)
        : !distributed
            ? (t('غير موزّع', 'Undistributed'), AppColors.infoDark, AppColors.infoLight)
            : online
                ? (t('متصل', 'Online'), AppColors.success, AppColors.successLight)
                : (t('غير متصل', 'Offline'), AppColors.textSecondary, AppColors.surfaceLight);
    return Container(
      margin: const EdgeInsets.only(bottom: 8),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: AppColors.cardBorder),
      ),
      child: Row(children: [
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text('${row['name'] ?? ''}', style: TextStyle(fontSize: 14, fontWeight: FontWeight.w800, color: AppColors.ink)),
            const SizedBox(height: 2),
            Text(
              [
                '${row['typeAr'] ?? ''}',
                // النطاق كله (كل محافظات المشرف)، ولو السيرفر قديم: محافظته الأساسية.
                if ('${row['areasText'] ?? ''}'.isNotEmpty)
                  supervisorAreasShort('${row['areasText']}')
                else ...[
                  row['allCities'] == true || cities.isEmpty ? t('كل المدن', 'All cities') : cities.join('، '),
                  '${row['governorate'] ?? ''}',
                ],
              ].where((e) => e.isNotEmpty).join(' · '),
              style: TextStyle(fontSize: 12, color: AppColors.textSecondary),
            ),
          ]),
        ),
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
          decoration: BoxDecoration(color: bg, borderRadius: BorderRadius.circular(10)),
          child: Text(label, style: TextStyle(fontSize: 11, fontWeight: FontWeight.w800, color: fg)),
        ),
      ]),
    );
  }
}
