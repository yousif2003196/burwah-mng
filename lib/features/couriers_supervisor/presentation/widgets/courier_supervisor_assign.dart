import 'package:flutter/material.dart';

import 'package:barwah_app/core/di/injection_container.dart';
import 'package:barwah_app/core/network/json_read.dart';
import 'package:barwah_app/core/network/ops_api.dart';
import 'package:barwah_app/core/theme/app_colors.dart';
import 'package:barwah_app/core/widgets/ops_ui.dart';

/// إسناد المندوب لمشرف مناديب بالاسم: المدير التنفيذي (أي مشرف)، ومدير الحركة (لمندوب من غير مشرف في نطاقه،
/// ولمشرفين المناديب بتوعه بس — السيرفر بيرجّعله مشرفينه بس). غيرهم السيرفر بيرفض بـ 403.
/// المشرف المسنود بيتابع المندوب زي مناديب مدنه بالظبط (الطلب والمتابعة والعهدة)،
/// والمندوب بيختفي من «طلبات مناديب من غير مشرف».
String _path(int courierId) => 'api/CouriersSupervisor/couriers/$courierId/supervisor';

/// بيفتح شيت اختيار المشرف. بيرجع true لو الإسناد اتغيّر.
Future<bool> showAssignCourierSupervisorSheet(BuildContext context, {required int courierId}) async {
  final r = await OpsApi.guard(() async => asJson(await sl<OpsApi>().get(_path(courierId))));
  if (!context.mounted) return false;
  final data = r.fold((f) {
    ScaffoldMessenger.maybeOf(context)?.showSnackBar(SnackBar(content: Text(f.message), backgroundColor: AppColors.danger));
    return null;
  }, (d) => d);
  if (data == null) return false;
  final saved = await showOpsSheet<bool>(context, (_) => _AssignSheet(courierId: courierId, data: data));
  return saved == true;
}

/// كارت في صفحة المندوب: مين مشرف المناديب المسنود له، وزرار الإسناد/التغيير.
/// مبيظهرش غير للمدير التنفيذي ومدير الحركة (الطلب بيرجع 403 لغيرهم فالكارت بيستخبى).
class CourierSupervisorCard extends StatefulWidget {
  const CourierSupervisorCard({super.key, required this.courierId, this.onChanged});

  final int courierId;

  /// اتغيّر الإسناد (والمندوب ممكن يكون خرج من «طلبات من غير مشرف»).
  final VoidCallback? onChanged;

  @override
  State<CourierSupervisorCard> createState() => _CourierSupervisorCardState();
}

class _CourierSupervisorCardState extends State<CourierSupervisorCard> {
  Map<String, dynamic>? _data;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final r = await OpsApi.guard(() async => asJson(await sl<OpsApi>().get(_path(widget.courierId))));
    if (!mounted) return;
    r.fold((_) {}, (d) => setState(() => _data = d));
  }

  Future<void> _assign() async {
    if (await showAssignCourierSupervisorSheet(context, courierId: widget.courierId) && mounted) {
      await _load();
      widget.onChanged?.call();
    }
  }

  @override
  Widget build(BuildContext context) {
    final data = _data;
    if (data == null) return const SizedBox.shrink();
    final assignedId = data.intOrNull('assignedSupervisorId');
    final sups = data.objs('supervisors');
    final assigned = sups.where((s) => s.integer('id') == assignedId).firstOrNull;
    final covering = sups.where((s) => s.flag('coversPlace')).toList();
    final String text;
    if (assigned != null) {
      text = tr(context, 'مسنود للمشرف ${assigned.str('name')}، وهو اللي بيتابعه', 'Assigned to ${assigned.str('name')}, who follows him');
    } else if (covering.isNotEmpty) {
      text = tr(context, 'بيتابعه مشرف مدينته: ${covering.map((s) => s.str('name')).join('، ')}',
          'Followed by his city supervisor: ${covering.map((s) => s.str('name')).join(', ')}');
    } else {
      text = tr(context, 'مفيش مشرف مناديب بيتابعه. اسنده لمشرف عشان يتابع عملياته.',
          'No couriers supervisor follows him. Assign one to follow his work.');
    }
    final none = assigned == null && covering.isEmpty;
    return OpsCard(
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        OpsSectionTitle(tr(context, 'مشرف المناديب', 'Couriers supervisor')),
        Container(
          width: double.infinity,
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            color: none ? AppColors.warningLight : AppColors.successLight,
            borderRadius: BorderRadius.circular(14),
          ),
          child: Text(
            text,
            style: TextStyle(
              fontWeight: FontWeight.w700,
              color: none ? AppColors.warningDark : AppColors.successDark,
              height: 1.5,
            ),
          ),
        ),
        const SizedBox(height: 10),
        OpsButton(
          label: assigned == null
              ? tr(context, 'إسناد لمشرف مناديب', 'Assign to a supervisor')
              : tr(context, 'تغيير المشرف', 'Change supervisor'),
          icon: Icons.person_add_alt_1_outlined,
          kind: none ? OpsButtonKind.primary : OpsButtonKind.outline,
          onPressed: _assign,
        ),
      ]),
    );
  }
}

class _AssignSheet extends StatefulWidget {
  const _AssignSheet({required this.courierId, required this.data});

  final int courierId;
  final Map<String, dynamic> data;

  @override
  State<_AssignSheet> createState() => _AssignSheetState();
}

class _AssignSheetState extends State<_AssignSheet> {
  late int? _selected = widget.data.intOrNull('assignedSupervisorId');
  String _query = '';
  bool _busy = false;

  int? get _current => widget.data.intOrNull('assignedSupervisorId');

  Future<void> _save(int? supervisorId) async {
    setState(() => _busy = true);
    final ok = await runAction(context, () async {
      final r = await OpsApi.guard(() => sl<OpsApi>().put(_path(widget.courierId), {'supervisorId': supervisorId}));
      return r.fold((f) => (ok: false, message: f.message), (s) => (ok: true, message: s.message));
    });
    if (!mounted) return;
    setState(() => _busy = false);
    if (ok) Navigator.of(context).pop(true);
  }

  @override
  Widget build(BuildContext context) {
    final all = widget.data.objs('supervisors');
    final q = _query.trim();
    final sups = q.isEmpty
        ? all
        : all.where((s) => s.str('name').contains(q) || s.str('phone').contains(q) || s.str('governorate').contains(q)).toList();
    final place = [widget.data.str('city'), widget.data.str('governorate')].where((s) => s.isNotEmpty).join(' · ');
    return OpsSheetBody(
      title: tr(context, 'إسناد لمشرف مناديب', 'Assign to a couriers supervisor'),
      subtitle: place.isEmpty
          ? tr(context, 'المندوب ملوش مدينة. المشرف اللي تختاره هو اللي هيتابع عملياته.', 'No city yet. The supervisor you pick will follow him.')
          : tr(context, 'المندوب في $place. المشرف اللي تختاره هو اللي هيتابع عملياته.', 'Courier in $place. The supervisor you pick will follow him.'),
      icon: Icons.person_add_alt_1_outlined,
      children: [
        if (all.isEmpty)
          OpsNote(tr(context, 'مفيش مشرفين مناديب لسه. ضيف مشرف مناديب الأول.', 'No couriers supervisors yet. Add one first.'),
              tone: OpsTone.warning)
        else ...[
          if (all.length > 6)
            OpsSearchField(
              hint: tr(context, 'ابحث بالاسم أو التليفون أو المحافظة', 'Search by name, phone or governorate'),
              onChanged: (v) => setState(() => _query = v),
            ),
          for (final s in sups) _tile(s),
          if (sups.isEmpty)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 16),
              child: Center(child: Text(tr(context, 'مفيش نتايج', 'No results'), style: TextStyle(color: AppColors.textSecondary))),
            ),
        ],
      ],
      actions: [
        OpsButton(
          label: tr(context, 'إسناد', 'Assign'),
          busy: _busy,
          onPressed: _selected != null && _selected != _current && !_busy ? () => _save(_selected) : null,
        ),
        if (_current != null)
          OpsButton(
            label: tr(context, 'شيل الإسناد', 'Remove'),
            kind: OpsButtonKind.outline,
            onPressed: _busy ? null : () => _save(null),
          ),
      ],
    );
  }

  Widget _tile(Map<String, dynamic> s) {
    final id = s.integer('id');
    final selected = _selected == id;
    final cities = s.strs('cities');
    // النطاق كله (كل المحافظات)، ولو السيرفر قديم: محافظته الأساسية ومدنها.
    final where = s.str(
      'areasText',
      [
        s.str('governorate'),
        if (cities.isNotEmpty) cities.take(4).join('، ') + (cities.length > 4 ? '…' : ''),
      ].where((x) => x.isNotEmpty).join(' · '),
    );
    final assignedCount = s.integer('assignedCouriers');
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: InkWell(
        borderRadius: BorderRadius.circular(14),
        onTap: () => setState(() => _selected = id),
        child: Container(
          padding: const EdgeInsets.all(10),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: selected ? AppColors.primaryDark : AppColors.borderMedium, width: selected ? 2 : 1),
          ),
          child: Row(children: [
            OpsAvatar(name: s.str('name'), image: s.str('image'), size: 38),
            const SizedBox(width: 10),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(s.str('name'), style: TextStyle(fontWeight: FontWeight.w800, color: AppColors.ink)),
                Text(
                  where.isEmpty ? tr(context, 'لسه ملوش محافظة', 'No governorate yet') : where,
                  style: TextStyle(fontSize: 12, color: AppColors.textSecondary),
                ),
                const SizedBox(height: 4),
                Wrap(spacing: 6, runSpacing: 4, children: [
                  if (s.flag('coversPlace')) OpsBadge(tr(context, 'مغطّي مدينة المندوب', "Covers the courier's city"), tone: OpsTone.success)
                  else if (s.flag('sameGovernorate')) OpsBadge(tr(context, 'نفس المحافظة', 'Same governorate'), tone: OpsTone.info),
                  if (!s.flag('distributed')) OpsBadge(tr(context, 'لسه ما اتحددتش مدنه', 'No cities yet'), tone: OpsTone.warning),
                  if (assignedCount > 0)
                    OpsBadge(tr(context, '$assignedCount مسنودين له', '$assignedCount assigned')),
                ]),
              ]),
            ),
            Icon(selected ? Icons.radio_button_checked : Icons.radio_button_off,
                color: selected ? AppColors.primaryDark : AppColors.textMuted),
          ]),
        ),
      ),
    );
  }
}
