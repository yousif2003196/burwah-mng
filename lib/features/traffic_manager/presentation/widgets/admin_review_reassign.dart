import 'package:flutter/material.dart';

import 'package:barwah_app/core/di/injection_container.dart';
import 'package:barwah_app/core/network/json_read.dart';
import 'package:barwah_app/core/network/ops_api.dart';
import 'package:barwah_app/core/theme/app_colors.dart';
import 'package:barwah_app/core/widgets/ops_ui.dart';

/// الأدمن يسند عنصر مستني مراجعة (إعلان منتجات/مستعمل، طلب وصلني، طلب خدمة، مشوار وصلني)
/// لأي مشرف شغال من نفس القسم، حتى لو برّه منطقة العنصر (api/Admin/review-assign).
const _base = 'api/Admin/review-assign';

/// الأنواع اللي بتتسند من الشيت ده (نفس مفاتيح «شغل المشرفين»).
const adminReassignableSubs = {'ad', 'used_ad', 'wasalny', 'service', 'ride'};

/// بيفتح شيت اختيار المشرف. بيرجع true لو العنصر اتسند.
Future<bool> showAdminReviewReassignSheet(BuildContext context, {required String sub, required int id}) async {
  final r = await OpsApi.guard(
      () async => asJson(await sl<OpsApi>().get('$_base/candidates', query: {'sub': sub, 'id': id})));
  if (!context.mounted) return false;
  final data = r.fold((f) {
    ScaffoldMessenger.maybeOf(context)
        ?.showSnackBar(SnackBar(content: Text(f.message), backgroundColor: AppColors.danger));
    return null;
  }, (d) => d);
  if (data == null) return false;
  final saved = await showOpsSheet<bool>(context, (_) => _ReassignSheet(sub: sub, id: id, data: data));
  return saved == true;
}

class _ReassignSheet extends StatefulWidget {
  const _ReassignSheet({required this.sub, required this.id, required this.data});

  final String sub;
  final int id;
  final Map<String, dynamic> data;

  @override
  State<_ReassignSheet> createState() => _ReassignSheetState();
}

class _ReassignSheetState extends State<_ReassignSheet> {
  final _note = TextEditingController();
  late final int? _current = widget.data.intOrNull('assignedToId');
  late int? _selected = _current;
  String _query = '';
  bool _busy = false;

  @override
  void dispose() {
    _note.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    final target = _selected;
    if (target == null) return;
    setState(() => _busy = true);
    final ok = await runAction(context, () async {
      final r = await OpsApi.guard(() => sl<OpsApi>().post(_base, {
            'sub': widget.sub,
            'id': widget.id,
            'supervisorId': target,
            'note': _note.text.trim(),
          }));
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
        : all.where((s) => s.str('name').contains(q) || s.str('areasText').contains(q) || s.str('managerName').contains(q)).toList();
    final place = widget.data.str('place');
    return OpsSheetBody(
      title: tr(context, 'إسناد لمشرف تاني', 'Assign to another supervisor'),
      subtitle: tr(
        context,
        '${place.isEmpty ? '' : '$place. '}المشرف اللي تختاره بيتبلّغ والعنصر بيظهر عنده لحد ما ياخد فيه قرار، حتى لو برّه منطقته.',
        '${place.isEmpty ? '' : '$place. '}The supervisor you pick is notified and sees it until a decision, even outside his area.',
      ),
      icon: Icons.swap_horiz_rounded,
      actions: [
        OpsButton(
          label: tr(context, 'إسناد', 'Assign'),
          busy: _busy,
          onPressed: _selected != null && _selected != _current && !_busy ? _save : null,
        ),
      ],
      children: [
        if (all.isEmpty)
          OpsNote(tr(context, 'مفيش مشرفين شغالين من القسم ده.', 'No active supervisors in this department.'),
              tone: OpsTone.warning)
        else ...[
          if (all.length > 6)
            OpsSearchField(
              hint: tr(context, 'ابحث بالاسم أو المنطقة أو مدير الحركة', 'Search by name, area or traffic manager'),
              onChanged: (v) => setState(() => _query = v),
            ),
          for (final s in sups) _tile(s),
          if (sups.isEmpty)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 16),
              child: Center(
                  child: Text(tr(context, 'مفيش نتايج', 'No results'), style: TextStyle(color: AppColors.textSecondary))),
            ),
          const SizedBox(height: 4),
          OpsField(
            label: tr(context, 'ملاحظة للمشرف (اختياري)', 'Note to the supervisor (optional)'),
            controller: _note,
            maxLines: 2,
          ),
        ],
      ],
    );
  }

  Widget _tile(Map<String, dynamic> s) {
    final id = s.integer('id');
    final selected = _selected == id;
    final where = s.str('areasText');
    final manager = s.str('managerName');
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
                  [
                    where.isEmpty ? tr(context, 'ملوش منطقة (مشرف عام)', 'No area (general)') : where,
                    if (manager.isNotEmpty) tr(context, 'مدير الحركة: $manager', 'Manager: $manager'),
                  ].join(' • '),
                  style: TextStyle(fontSize: 12, color: AppColors.textSecondary),
                ),
                const SizedBox(height: 4),
                Wrap(spacing: 6, runSpacing: 4, children: [
                  if (s.flag('current')) OpsBadge(tr(context, 'متسند له دلوقتي', 'Assigned now'), tone: OpsTone.warning),
                  if (s.flag('coversItem'))
                    OpsBadge(tr(context, 'مغطّي المنطقة', 'Covers the area'), tone: OpsTone.success)
                  else if (s.flag('sameGovernorate'))
                    OpsBadge(tr(context, 'نفس المحافظة', 'Same governorate'), tone: OpsTone.info),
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
