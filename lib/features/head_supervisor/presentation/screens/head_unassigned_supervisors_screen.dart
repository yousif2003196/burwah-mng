import 'package:flutter/material.dart';

import 'package:barwah_app/core/widgets/supervisor_areas_view.dart';
import 'package:barwah_app/core/di/injection_container.dart';
import 'package:barwah_app/core/theme/app_colors.dart';
import 'package:barwah_app/features/head_supervisor/data/datasources/head_supervisor_api_data_source.dart';
import 'package:barwah_app/features/head_supervisor/domain/entities/head_supervisor_account.dart';
import 'package:barwah_app/features/head_supervisor/presentation/utils/head_supervisor_text.dart';

/// المشرفين اللي ملهمش مدير حركة شغال (أو لسه ما اتحددتش مدنهم). المدير التنفيذي
/// بيختار مشرف أو أكتر ويوزّعهم على أي مدير حركة: مدير الحركة مش مربوط بمحافظة،
/// والمشرف بيفضل بنفس محافظته ومدنه.
/// بترجع `true` لو حصل توزيع (عشان قايمة مديرين الحركة تتحدّث).
class HeadUnassignedSupervisorsScreen extends StatefulWidget {
  const HeadUnassignedSupervisorsScreen({super.key});

  @override
  State<HeadUnassignedSupervisorsScreen> createState() => _HeadUnassignedSupervisorsScreenState();
}

class _HeadUnassignedSupervisorsScreenState extends State<HeadUnassignedSupervisorsScreen> {
  late Future<Map<String, dynamic>> _data;
  final _selected = <int>{};
  String _reason = 'all';
  bool _assignedAny = false;

  HeadSupervisorApiDataSource get _api => sl<HeadSupervisorApiDataSource>();

  @override
  void initState() {
    super.initState();
    _data = _api.getUnassignedSupervisors();
  }

  String _t(String ar, String en) => headSupervisorText(context, arabic: ar, english: en);

  Future<void> _reload() async {
    setState(() {
      _selected.clear();
      _data = _api.getUnassignedSupervisors();
    });
    await _data;
  }

  static int _int(Object? v) => v is num ? v.toInt() : int.tryParse('${v ?? ''}') ?? 0;
  static String _text(Object? v) => v == null ? '' : '$v'.trim();

  Future<void> _assign(List<Map<String, dynamic>> managers, List<Map<String, dynamic>> items) async {
    if (_selected.isEmpty) return;
    final picked = items.where((i) => _selected.contains(_int(i['id']))).toList();
    final result = await showModalBottomSheet<String>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      backgroundColor: AppColors.background,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(26))),
      builder: (_) => _AssignSheet(managers: managers, supervisors: picked),
    );
    if (!mounted || result == null) return;
    _assignedAny = true;
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(result)));
    await _reload();
  }

  @override
  Widget build(BuildContext context) {
    return PopScope<Object?>(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) Navigator.of(context).pop(_assignedAny);
      },
      child: Scaffold(
        backgroundColor: AppColors.scaffold,
        appBar: AppBar(
          title: Text(_t('مشرفين من غير مدير حركة', 'Supervisors without a manager'),
              style: TextStyle(color: AppColors.ink, fontWeight: FontWeight.bold, fontSize: 17)),
          backgroundColor: AppColors.surface,
          foregroundColor: AppColors.ink,
          elevation: 0,
          centerTitle: true,
        ),
        body: FutureBuilder<Map<String, dynamic>>(
          future: _data,
          builder: (context, snap) {
            if (snap.connectionState != ConnectionState.done) {
              return const Center(child: CircularProgressIndicator());
            }
            if (snap.hasError) {
              final error = snap.error;
              return _Message(
                icon: Icons.cloud_off_outlined,
                text: error is HeadSupervisorApiRejection
                    ? error.message
                    : _t('تعذر تحميل المشرفين من السيرفر.', 'Could not load supervisors.'),
                onRetry: _reload,
              );
            }
            final data = snap.data ?? const {};
            final managers = [for (final m in (data['managers'] as List? ?? const [])) if (m is Map) Map<String, dynamic>.from(m)];
            final all = [for (final i in (data['items'] as List? ?? const [])) if (i is Map) Map<String, dynamic>.from(i)];
            // «مديره اتحذف/اتعلّق» فلتر واحد للسببين.
            bool matches(Map<String, dynamic> i) => _reason == 'orphaned'
                ? (i['reason'] == 'manager_gone' || i['reason'] == 'manager_suspended')
                : i['reason'] == _reason;
            final items = _reason == 'all' ? all : all.where(matches).toList();
            return Column(children: [
              Expanded(
                child: RefreshIndicator(
                  onRefresh: _reload,
                  child: ListView(
                    physics: const AlwaysScrollableScrollPhysics(),
                    padding: const EdgeInsets.fromLTRB(16, 14, 16, 24),
                    children: [
                      _InfoCard(
                        text: _t(
                          'المشرفين اللي ملهمش مدير حركة شغال (ومنهم المشرفين القدام)، واللي مربوطين بمدير حركة بس لسه ما اتحددتش مدنهم. اختار واحد أو أكتر ووزّعهم على أي مدير حركة: محافظتهم ومدنهم بيفضلوا زي ما هم.',
                          'Supervisors without an active traffic manager (old ones included), and ones linked to a manager but without cities yet. Pick one or more and assign them to any traffic manager: their governorate and cities stay as they are.',
                        ),
                      ),
                      const SizedBox(height: 12),
                      Wrap(spacing: 8, runSpacing: 8, children: [
                        for (final f in [
                          ('all', _t('الكل', 'All'), _int(data['total'])),
                          ('no_governorate', _t('من غير محافظة', 'No governorate'), _int(data['noGovernorate'])),
                          ('no_manager', _t('من غير مدير حركة', 'No traffic manager'), _int(data['noManager'])),
                          ('with_manager', _t('عند مدير · لسه متوزّعوش', 'With a manager · no cities yet'), _int(data['withManager'])),
                          ('orphaned', _t('مديرهم اتحذف أو اتعلّق', 'Manager deleted or suspended'), _int(data['managerGone'])),
                        ])
                          if (f.$1 == 'all' || f.$3 > 0)
                          ChoiceChip(
                            label: Text('${f.$2} · ${f.$3}'),
                            selected: _reason == f.$1,
                            onSelected: (_) => setState(() => _reason = f.$1),
                            selectedColor: AppColors.primaryDark,
                            labelStyle: TextStyle(
                              color: _reason == f.$1 ? Colors.white : AppColors.ink,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                      ]),
                      const SizedBox(height: 12),
                      if (items.isEmpty)
                        _Message(
                          icon: Icons.verified_outlined,
                          text: _t('كل المشرفين متوزّعين على مديرين الحركة.', 'Every supervisor has a traffic manager.'),
                        ),
                      if (items.isNotEmpty)
                        Align(
                          alignment: AlignmentDirectional.centerEnd,
                          child: TextButton(
                            onPressed: () => setState(() {
                              final ids = items.map((i) => _int(i['id']));
                              if (ids.every(_selected.contains)) {
                                _selected.removeAll(ids);
                              } else {
                                _selected.addAll(ids);
                              }
                            }),
                            child: Text(_t('اختيار الكل', 'Select all')),
                          ),
                        ),
                      for (final s in items) _SupervisorTile(
                        row: s,
                        selected: _selected.contains(_int(s['id'])),
                        onChanged: (v) => setState(() => v ? _selected.add(_int(s['id'])) : _selected.remove(_int(s['id']))),
                      ),
                    ],
                  ),
                ),
              ),
              if (all.isNotEmpty)
                SafeArea(
                  top: false,
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(16, 8, 16, 12),
                    child: SizedBox(
                      width: double.infinity,
                      height: 50,
                      child: FilledButton.icon(
                        onPressed: _selected.isEmpty || managers.isEmpty ? null : () => _assign(managers, all),
                        icon: const Icon(Icons.group_add_outlined),
                        label: Text(
                          managers.isEmpty
                              ? _t('أضف مدير حركة الأول', 'Add a traffic manager first')
                              : _t('توزيع ${_selected.length} على مدير حركة', 'Assign ${_selected.length} to a manager'),
                          style: const TextStyle(fontWeight: FontWeight.w800),
                        ),
                        style: FilledButton.styleFrom(
                          backgroundColor: AppColors.primaryDark,
                          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
                        ),
                      ),
                    ),
                  ),
                ),
            ]);
          },
        ),
      ),
    );
  }
}

class _SupervisorTile extends StatelessWidget {
  const _SupervisorTile({required this.row, required this.selected, required this.onChanged});

  final Map<String, dynamic> row;
  final bool selected;
  final ValueChanged<bool> onChanged;

  @override
  Widget build(BuildContext context) {
    String t(String ar, String en) => headSupervisorText(context, arabic: ar, english: en);
    final name = _HeadUnassignedSupervisorsScreenState._text(row['name']);
    final type = _HeadUnassignedSupervisorsScreenState._text(row['typeAr']);
    final gov = _HeadUnassignedSupervisorsScreenState._text(row['governorate']);
    final areas = _HeadUnassignedSupervisorsScreenState._text(row['areasText']);
    final reason = row['reason'];
    final noGov = reason == 'no_governorate';
    final managerName = _HeadUnassignedSupervisorsScreenState._text(row['managerName']);
    final badge = switch (reason) {
      'no_governorate' => t('من غير محافظة', 'No governorate'),
      'with_manager' => t('عند $managerName · لسه متوزّعش', 'With $managerName · no cities'),
      'manager_gone' => t('$gov · مدير الحركة بتاعه اتحذف', '$gov · his traffic manager was deleted'),
      'manager_suspended' => t('$gov · مديره ($managerName) متعلّق', '$gov · manager ($managerName) suspended'),
      _ => t('$gov · من غير مدير', '$gov · no manager'),
    };
    final contact = [row['email'], row['phone']].map(_HeadUnassignedSupervisorsScreenState._text).where((e) => e.isNotEmpty).join(' · ');
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Material(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(18),
        child: InkWell(
          borderRadius: BorderRadius.circular(18),
          onTap: () => onChanged(!selected),
          child: Container(
            padding: const EdgeInsets.fromLTRB(6, 10, 14, 10),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(18),
              border: Border.all(color: selected ? AppColors.primaryDark : AppColors.cardBorder, width: selected ? 1.5 : 1),
            ),
            child: Row(children: [
              Checkbox(value: selected, onChanged: (v) => onChanged(v ?? false)),
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(name, style: TextStyle(fontWeight: FontWeight.w800, color: AppColors.ink)),
                  Text(type, style: TextStyle(fontSize: 12.5, color: AppColors.textSecondary)),
                  if (areas.isNotEmpty)
                    SupervisorAreasSummary(areas),
                  if (contact.isNotEmpty)
                    Text(contact, style: TextStyle(fontSize: 11.5, color: AppColors.textMuted)),
                ]),
              ),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                decoration: BoxDecoration(
                  color: noGov ? AppColors.warningLight : AppColors.infoLight,
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Text(
                  badge,
                  style: TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.w800,
                    color: noGov ? AppColors.warningDark : AppColors.info,
                  ),
                ),
              ),
            ]),
          ),
        ),
      ),
    );
  }
}

/// اختيار مدير الحركة + ملاحظة اختيارية، وبعدين التوزيع. يرجع رسالة السيرفر.
class _AssignSheet extends StatefulWidget {
  const _AssignSheet({required this.managers, required this.supervisors});

  final List<Map<String, dynamic>> managers;
  final List<Map<String, dynamic>> supervisors;

  @override
  State<_AssignSheet> createState() => _AssignSheetState();
}

class _AssignSheetState extends State<_AssignSheet> {
  final _note = TextEditingController();
  int? _managerId;
  bool _saving = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    // لو كل المختارين من محافظة واحدة ومدير حركة واحد بس عنده مشرفين فيها: نقترحه.
    final govs = widget.supervisors.map((s) => s['governorateId']).toSet();
    if (govs.length == 1 && govs.first != null) {
      final there = widget.managers.where((m) => (m['governorateIds'] as List? ?? const []).contains(govs.first)).toList();
      if (there.length == 1) _managerId = _HeadUnassignedSupervisorsScreenState._int(there.first['id']);
    }
  }

  @override
  void dispose() {
    _note.dispose();
    super.dispose();
  }

  String _t(String ar, String en) => headSupervisorText(context, arabic: ar, english: en);

  Future<void> _submit() async {
    final id = _managerId;
    if (id == null) return;
    setState(() {
      _saving = true;
      _error = null;
    });
    try {
      final message = await sl<HeadSupervisorApiDataSource>().assignSupervisorsToManager(
        managerId: id,
        supervisorIds: [for (final s in widget.supervisors) _HeadUnassignedSupervisorsScreenState._int(s['id'])],
        note: _note.text.trim().isEmpty ? null : _note.text.trim(),
      );
      if (mounted) Navigator.of(context).pop(message.isEmpty ? _t('تم التوزيع', 'Assigned') : message);
    } on HeadSupervisorApiRejection catch (r) {
      if (mounted) setState(() => _error = r.message);
    } catch (_) {
      if (mounted) setState(() => _error = _t('تعذر التوزيع، حاول تاني.', 'Could not assign, try again.'));
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(context).bottom),
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(18, 12, 18, 18),
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, mainAxisSize: MainAxisSize.min, children: [
          Center(
            child: Container(
              width: 42,
              height: 4,
              decoration: BoxDecoration(color: AppColors.cardBorder, borderRadius: BorderRadius.circular(4)),
            ),
          ),
          const SizedBox(height: 14),
          Text(_t('توزيع ${widget.supervisors.length} مشرف على مدير حركة', 'Assign ${widget.supervisors.length} supervisors'),
              style: TextStyle(fontSize: 17, fontWeight: FontWeight.w900, color: AppColors.ink)),
          const SizedBox(height: 4),
          Text(
            widget.supervisors.map((s) => _HeadUnassignedSupervisorsScreenState._text(s['name'])).join('، '),
            style: TextStyle(fontSize: 12.5, color: AppColors.textSecondary),
          ),
          const SizedBox(height: 14),
          Text(_t('مدير الحركة', 'Traffic manager'), style: TextStyle(fontWeight: FontWeight.w800, color: AppColors.ink)),
          const SizedBox(height: 6),
          RadioGroup<int>(
            groupValue: _managerId,
            onChanged: (v) {
              if (!_saving && v != null) setState(() => _managerId = v);
            },
            child: Column(children: [
              for (final m in widget.managers)
                RadioListTile<int>(
                  value: _HeadUnassignedSupervisorsScreenState._int(m['id']),
                  contentPadding: EdgeInsets.zero,
                  title: Text(_HeadUnassignedSupervisorsScreenState._text(m['name']),
                      style: TextStyle(fontWeight: FontWeight.w700, color: AppColors.ink)),
                  subtitle: Text(_HeadUnassignedSupervisorsScreenState._text(m['governorate']).isEmpty
                      ? _t('${_HeadUnassignedSupervisorsScreenState._int(m['supervisors'])} مشرف · لسه ملوش مشرفين في محافظات',
                          '${_HeadUnassignedSupervisorsScreenState._int(m['supervisors'])} supervisors · none placed yet')
                      : _t('${_HeadUnassignedSupervisorsScreenState._int(m['supervisors'])} مشرف · في ${_HeadUnassignedSupervisorsScreenState._text(m['governorate'])}',
                          '${_HeadUnassignedSupervisorsScreenState._int(m['supervisors'])} supervisors · in ${_HeadUnassignedSupervisorsScreenState._text(m['governorateEn']).isEmpty ? _HeadUnassignedSupervisorsScreenState._text(m['governorate']) : _HeadUnassignedSupervisorsScreenState._text(m['governorateEn'])}')),
                ),
            ]),
          ),
          const SizedBox(height: 8),
          TextField(
            controller: _note,
            maxLines: 2,
            enabled: !_saving,
            decoration: InputDecoration(
              labelText: _t('ملاحظة لمدير الحركة (اختياري)', 'Note to the manager (optional)'),
              filled: true,
              fillColor: AppColors.surface,
              border: OutlineInputBorder(borderRadius: BorderRadius.circular(14)),
            ),
          ),
          if (_error != null) ...[
            const SizedBox(height: 10),
            Text(_error!, style: TextStyle(color: AppColors.danger, fontWeight: FontWeight.w700)),
          ],
          const SizedBox(height: 14),
          SizedBox(
            height: 50,
            child: FilledButton(
              onPressed: _managerId == null || _saving ? null : _submit,
              style: FilledButton.styleFrom(
                backgroundColor: AppColors.primaryDark,
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
              ),
              child: _saving
                  ? const SizedBox(width: 22, height: 22, child: CircularProgressIndicator(strokeWidth: 2.4, color: Colors.white))
                  : Text(_t('توزيع وإبلاغ مدير الحركة', 'Assign and notify the manager'),
                      style: const TextStyle(fontWeight: FontWeight.w800)),
            ),
          ),
        ]),
      ),
    );
  }
}

class _InfoCard extends StatelessWidget {
  const _InfoCard({required this.text});
  final String text;

  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: AppColors.infoLight,
          borderRadius: BorderRadius.circular(16),
        ),
        child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Icon(Icons.info_outline, color: AppColors.info, size: 20),
          const SizedBox(width: 8),
          Expanded(child: Text(text, style: TextStyle(fontSize: 12.5, color: AppColors.ink, height: 1.5))),
        ]),
      );
}

class _Message extends StatelessWidget {
  const _Message({required this.icon, required this.text, this.onRetry});
  final IconData icon;
  final String text;
  final Future<void> Function()? onRetry;

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.symmetric(vertical: 40, horizontal: 24),
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          Icon(icon, size: 40, color: AppColors.textMuted),
          const SizedBox(height: 10),
          Text(text, textAlign: TextAlign.center, style: TextStyle(color: AppColors.textSecondary)),
          if (onRetry != null) ...[
            const SizedBox(height: 12),
            OutlinedButton.icon(
              onPressed: onRetry,
              icon: const Icon(Icons.refresh),
              label: Text(headSupervisorText(context, arabic: 'إعادة المحاولة', english: 'Retry')),
            ),
          ],
        ]),
      );
}

/// كارت في قايمة مديرين الحركة: «N مشرف من غير مدير حركة · وزّعهم». بيختفي
/// لما مفيش. [onAssigned] بيتنادى بعد أي توزيع عشان أرقام مديرين الحركة تتحدّث.
class HeadUnassignedSupervisorsBanner extends StatefulWidget {
  const HeadUnassignedSupervisorsBanner({super.key, this.onAssigned});

  final VoidCallback? onAssigned;

  @override
  State<HeadUnassignedSupervisorsBanner> createState() => _HeadUnassignedSupervisorsBannerState();
}

class _HeadUnassignedSupervisorsBannerState extends State<HeadUnassignedSupervisorsBanner> {
  late Future<Map<String, dynamic>> _data;

  @override
  void initState() {
    super.initState();
    _data = sl<HeadSupervisorApiDataSource>().getUnassignedSupervisors();
  }

  Future<void> _open() async {
    final assigned = await Navigator.of(context).push<bool>(
      MaterialPageRoute(builder: (_) => const HeadUnassignedSupervisorsScreen()),
    );
    if (!mounted) return;
    setState(() => _data = sl<HeadSupervisorApiDataSource>().getUnassignedSupervisors());
    if (assigned == true) widget.onAssigned?.call();
  }

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<Map<String, dynamic>>(
      future: _data,
      builder: (context, snap) {
        final total = _HeadUnassignedSupervisorsScreenState._int(snap.data?['total']);
        if (total == 0) return const SizedBox.shrink();
        String t(String ar, String en) => headSupervisorText(context, arabic: ar, english: en);
        return Padding(
          padding: const EdgeInsets.only(bottom: 12),
          child: Material(
            color: AppColors.warningLight,
            borderRadius: BorderRadius.circular(18),
            child: InkWell(
              borderRadius: BorderRadius.circular(18),
              onTap: _open,
              child: Padding(
                padding: const EdgeInsets.all(14),
                child: Row(children: [
                  Icon(Icons.group_add_outlined, color: AppColors.warningDark),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Text(t('$total مشرف من غير مدير حركة', '$total supervisors without a manager'),
                          style: TextStyle(fontWeight: FontWeight.w900, color: AppColors.ink)),
                      Text(t('وزّعهم على مديرين الحركة عشان يظهروا عندهم', 'Assign them so their managers see them'),
                          style: TextStyle(fontSize: 12, color: AppColors.textSecondary)),
                    ]),
                  ),
                  Icon(Icons.chevron_left, color: AppColors.warningDark),
                ]),
              ),
            ),
          ),
        );
      },
    );
  }
}
