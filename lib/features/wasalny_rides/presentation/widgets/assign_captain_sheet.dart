import 'package:flutter/material.dart';

import 'package:barwah_app/core/di/injection_container.dart';
import 'package:barwah_app/core/network/json_read.dart';
import 'package:barwah_app/core/network/ops_api.dart';
import 'package:barwah_app/core/theme/app_colors.dart';
import 'package:barwah_app/core/widgets/ops_ui.dart';

/// الأدمن يسند طلب وصلني (مش مشوار المطار) لكابتن وصلني مقبول من نفس نوع المركبة
/// (api/WasalnySupervisor/rides/{id}/captains و assign-captain).
String _base(int rideId) => 'api/WasalnySupervisor/rides/$rideId';

/// بيفتح شيت اختيار الكابتن. بيرجع true لو الطلب اتسند.
Future<bool> showAssignCaptainSheet(BuildContext context, {required int rideId}) async {
  final r = await OpsApi.guard(() async => asJson(await sl<OpsApi>().get('${_base(rideId)}/captains')));
  if (!context.mounted) return false;
  final data = r.fold((f) {
    ScaffoldMessenger.maybeOf(context)
        ?.showSnackBar(SnackBar(content: Text(f.message), backgroundColor: AppColors.danger));
    return null;
  }, (d) => d);
  if (data == null) return false;
  final saved = await showOpsSheet<bool>(context, (_) => _CaptainSheet(rideId: rideId, data: data));
  return saved == true;
}

class _CaptainSheet extends StatefulWidget {
  const _CaptainSheet({required this.rideId, required this.data});

  final int rideId;
  final Map<String, dynamic> data;

  @override
  State<_CaptainSheet> createState() => _CaptainSheetState();
}

class _CaptainSheetState extends State<_CaptainSheet> {
  final _note = TextEditingController();
  late final int? _current = widget.data.intOrNull('assignedCaptainId');
  late int? _selected = _current;
  String _query = '';
  bool _busy = false;

  @override
  void dispose() {
    _note.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    final captain = _selected;
    if (captain == null) return;
    setState(() => _busy = true);
    final ok = await runAction(context, () async {
      final r = await OpsApi.guard(() => sl<OpsApi>().post('${_base(widget.rideId)}/assign-captain', {
            'captainId': captain,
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
    final all = widget.data.objs('captains');
    final q = _query.trim();
    final list = q.isEmpty
        ? all
        : all.where((c) => c.str('name').contains(q) || c.str('phone').contains(q) || c.str('place').contains(q)).toList();
    final vehicle = widget.data.str('vehicle');
    return OpsSheetBody(
      title: tr(context, 'إسناد لكابتن', 'Assign to a captain'),
      subtitle: vehicle.isEmpty
          ? tr(context, 'الكابتن هيتبلّغ والعميل كمان.', 'The captain and the customer are notified.')
          : tr(context, 'كباتن بمركبة $vehicle بس. الكابتن هيتبلّغ والعميل كمان.',
              'Only $vehicle captains. The captain and the customer are notified.'),
      icon: Icons.local_taxi_outlined,
      actions: [
        OpsButton(
          label: tr(context, 'إسناد', 'Assign'),
          busy: _busy,
          onPressed: _selected != null && _selected != _current && !_busy ? _save : null,
        ),
      ],
      children: [
        if (all.isEmpty)
          OpsNote(tr(context, 'مفيش كباتن مقبولين من نفس النوع.', 'No approved captains of this type.'),
              tone: OpsTone.warning)
        else ...[
          if (all.length > 6)
            OpsSearchField(
              hint: tr(context, 'ابحث بالاسم أو التليفون أو المكان', 'Search by name, phone or place'),
              onChanged: (v) => setState(() => _query = v),
            ),
          for (final c in list) _tile(c),
          if (list.isEmpty)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 16),
              child: Center(
                  child: Text(tr(context, 'مفيش نتايج', 'No results'), style: TextStyle(color: AppColors.textSecondary))),
            ),
          const SizedBox(height: 4),
          OpsField(label: tr(context, 'ملاحظة (اختياري)', 'Note (optional)'), controller: _note, maxLines: 2),
        ],
      ],
    );
  }

  Widget _tile(Map<String, dynamic> c) {
    final id = c.integer('id');
    final selected = _selected == id;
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
            OpsAvatar(name: c.str('name'), image: c.str('image'), size: 38),
            const SizedBox(width: 10),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(c.str('name'), style: TextStyle(fontWeight: FontWeight.w800, color: AppColors.ink)),
                Text(
                  [c.str('vehicle'), c.str('place'), c.str('phone')].where((x) => x.isNotEmpty).join(' • '),
                  style: TextStyle(fontSize: 12, color: AppColors.textSecondary),
                ),
                const SizedBox(height: 4),
                Wrap(spacing: 6, runSpacing: 4, children: [
                  if (c.flag('current')) OpsBadge(tr(context, 'متسند له دلوقتي', 'Assigned now'), tone: OpsTone.warning),
                  if (c.flag('sameGovernorate')) OpsBadge(tr(context, 'نفس المحافظة', 'Same governorate'), tone: OpsTone.info),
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
