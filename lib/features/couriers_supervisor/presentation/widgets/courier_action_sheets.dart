import 'package:flutter/material.dart';

import 'package:barwah_app/core/theme/app_colors.dart';
import 'package:barwah_app/core/widgets/ops_ui.dart';
import 'package:barwah_app/features/couriers_supervisor/domain/entities/couriers_entities.dart';
import 'package:barwah_app/features/couriers_supervisor/presentation/widgets/cs_common.dart';

/// Sheets for actions on an approved courier: cancel trip (CancelTrip.png),
/// suspend (Suspend.png), collect cash (CashCollect.png). Each returns true
/// when the server accepted the action.

Future<bool> showCancelTripSheet(BuildContext context, {required int orderId, required String courierName}) async =>
    await showOpsSheet<bool>(context, (_) => _CancelTripSheet(orderId: orderId, courierName: courierName)) ?? false;

Future<bool> showSuspendCourierSheet(BuildContext context, {required int courierId, required String name, required bool hasActiveOrder}) async =>
    await showOpsSheet<bool>(context, (_) => _SuspendSheet(courierId: courierId, name: name, hasActiveOrder: hasActiveOrder)) ?? false;

Future<bool> showCashCollectSheet(BuildContext context, {required int courierId, required String name, required CourierCash cash}) async =>
    await showOpsSheet<bool>(context, (_) => _CashCollectSheet(courierId: courierId, name: name, cash: cash)) ?? false;

mixin _Busy<T extends StatefulWidget> on State<T> {
  bool busy = false;

  Future<void> submit(Future<bool> Function() action) async {
    setState(() => busy = true);
    final ok = await action();
    if (!mounted) return;
    setState(() => busy = false);
    if (ok) Navigator.of(context).pop(true);
  }
}

class _CancelTripSheet extends StatefulWidget {
  const _CancelTripSheet({required this.orderId, required this.courierName});
  final int orderId;
  final String courierName;

  @override
  State<_CancelTripSheet> createState() => _CancelTripSheetState();
}

class _CancelTripSheetState extends State<_CancelTripSheet> with _Busy {
  final _reasons = <String>{};
  final _details = TextEditingController();
  bool _notifyCustomer = true;
  String _next = 'reopen';
  AssignCandidate? _reassignTo;
  List<AssignCandidate>? _candidates;

  @override
  void dispose() {
    _details.dispose();
    super.dispose();
  }

  Future<void> _loadCandidates() async {
    final result = await csRepo.candidates(widget.orderId);
    if (!mounted) return;
    setState(() => _candidates = result.fold((_) => const [], (list) => list.where((c) => c.online && !c.atCashLimit).toList()));
  }

  @override
  Widget build(BuildContext context) {
    final reasons = [
      tr(context, 'المندوب اتأخر كتير', 'Courier is very late'),
      tr(context, 'المندوب مش بيرد', 'Courier not answering'),
      tr(context, 'عطل في الموتوسيكل', 'Vehicle breakdown'),
      tr(context, 'شكوى من العميل', 'Customer complaint'),
      tr(context, 'المندوب طلب الإلغاء', 'Courier asked to cancel'),
    ];
    final valid = (_reasons.isNotEmpty || _details.text.trim().length >= 3) && (_next != 'reassign' || _reassignTo != null);
    return OpsSheetBody(
      title: tr(context, 'إلغاء رحلة الطلب #${widget.orderId}', 'Cancel trip #${widget.orderId}'),
      subtitle: widget.courierName,
      icon: Icons.cancel_outlined,
      iconTone: OpsTone.danger,
      children: [
        OpsLabel(tr(context, 'السبب', 'Reason'), required: true),
        OpsChoiceWrap(
          options: reasons,
          isSelected: _reasons.contains,
          onTap: (r) => setState(() => _reasons.contains(r) ? _reasons.remove(r) : _reasons.add(r)),
        ),
        OpsField(label: tr(context, 'تفاصيل', 'Details'), controller: _details, maxLines: 2, onChanged: (_) => setState(() {})),
        OpsNote(tr(context, 'السبب هيتبعت للمندوب.', 'The reason is sent to the courier.')),
        SwitchListTile(
          value: _notifyCustomer,
          onChanged: (v) => setState(() => _notifyCustomer = v),
          contentPadding: EdgeInsets.zero,
          title: Text(tr(context, 'بلّغ العميل / المسئول عن الطلب', 'Notify the customer / order owner')),
        ),
        OpsLabel(tr(context, 'مصير الطلب', 'What happens to the order'), required: true),
        OpsSegmented(
          labels: [tr(context, 'يرجع لطلبات المنطقة', 'Back to area orders'), tr(context, 'يتسند لمندوب تاني', 'Reassign now')],
          index: _next == 'reassign' ? 1 : 0,
          onChanged: (i) {
            setState(() => _next = i == 1 ? 'reassign' : 'reopen');
            if (i == 1 && _candidates == null) _loadCandidates();
          },
        ),
        if (_next == 'reassign') ...[
          const SizedBox(height: 10),
          if (_candidates == null)
            const Center(child: Padding(padding: EdgeInsets.all(12), child: CircularProgressIndicator()))
          else if (_candidates!.isEmpty)
            OpsNote(tr(context, 'مفيش مناديب متاحين دلوقتي', 'No couriers available now'), tone: OpsTone.warning)
          else
            for (final c in _candidates!.take(8))
              RadioListTile<int>(
                value: c.id,
                groupValue: _reassignTo?.id,
                onChanged: (_) => setState(() => _reassignTo = c),
                contentPadding: EdgeInsets.zero,
                title: Text(c.name),
                subtitle: Text([
                  if (c.distanceKm != null) tr(context, '${c.distanceKm!.toStringAsFixed(1)} كم', '${c.distanceKm!.toStringAsFixed(1)} km'),
                  courierStateLabel(context, c.state),
                ].join(' · ')),
              ),
        ],
      ],
      actions: [
        OpsButton(
          label: tr(context, 'تأكيد الإلغاء', 'Confirm cancellation'),
          kind: OpsButtonKind.dangerSolid,
          busy: busy,
          onPressed: valid && !busy
              ? () => submit(() => perform(
                    context,
                    csRepo.cancelTrip(widget.orderId,
                        reasons: _reasons.toList(),
                        details: _details.text.trim(),
                        notifyCustomer: _notifyCustomer,
                        next: _next,
                        reassignTo: _reassignTo?.id),
                  ))
              : null,
        ),
      ],
    );
  }
}

class _SuspendSheet extends StatefulWidget {
  const _SuspendSheet({required this.courierId, required this.name, required this.hasActiveOrder});
  final int courierId;
  final String name;
  final bool hasActiveOrder;

  @override
  State<_SuspendSheet> createState() => _SuspendSheetState();
}

class _SuspendSheetState extends State<_SuspendSheet> with _Busy {
  static const _durations = ['day', '3days', 'week', 'manual'];
  String _duration = 'day';
  final _reason = TextEditingController();
  final _message = TextEditingController();
  String _activeOrder = 'finish';

  @override
  void dispose() {
    _reason.dispose();
    _message.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final labels = [
      tr(context, 'يوم', '1 day'),
      tr(context, '3 أيام', '3 days'),
      tr(context, 'أسبوع', '1 week'),
      tr(context, 'لحد ما أرجّعه', 'Until I restore'),
    ];
    return OpsSheetBody(
      title: tr(context, 'إيقاف ${widget.name}', 'Suspend ${widget.name}'),
      subtitle: tr(context, 'المندوب الموقوف مش بيستلم طلبات، والعهدة بتفضل عليه', 'A suspended courier gets no orders; cash stays on them'),
      icon: Icons.pause_circle_outline,
      iconTone: OpsTone.danger,
      children: [
        OpsLabel(tr(context, 'المدة', 'Duration'), required: true),
        Wrap(spacing: 8, runSpacing: 8, children: [
          for (var i = 0; i < _durations.length; i++)
            OpsPill(label: labels[i], selected: _duration == _durations[i], onTap: () => setState(() => _duration = _durations[i])),
        ]),
        const SizedBox(height: 14),
        OpsField(label: tr(context, 'السبب', 'Reason'), controller: _reason, required: true, onChanged: (_) => setState(() {})),
        OpsField(label: tr(context, 'رسالة للمندوب', 'Message to the courier'), controller: _message, maxLines: 3),
        if (widget.hasActiveOrder) ...[
          OpsLabel(tr(context, 'معاه طلب شغال', 'Has an active order')),
          OpsSegmented(
            labels: [tr(context, 'يكمّله ويتوقف بعده', 'Finish it first'), tr(context, 'يتوقف دلوقتي', 'Stop now')],
            index: _activeOrder == 'now' ? 1 : 0,
            onChanged: (i) => setState(() => _activeOrder = i == 1 ? 'now' : 'finish'),
          ),
          if (_activeOrder == 'now')
            Padding(
              padding: const EdgeInsets.only(top: 8),
              child: OpsNote(tr(context, 'الطلب هيرجع لقايمة الإسناد عشان يتسند لغيره.', 'The order goes back to assignment.'), tone: OpsTone.warning),
            ),
        ],
      ],
      actions: [
        OpsButton(
          label: tr(context, 'إيقاف المندوب', 'Suspend courier'),
          kind: OpsButtonKind.dangerSolid,
          busy: busy,
          onPressed: _reason.text.trim().length >= 2 && !busy
              ? () => submit(() => perform(
                    context,
                    csRepo.suspend(widget.courierId,
                        duration: _duration, reason: _reason.text.trim(), message: _message.text.trim(), activeOrder: _activeOrder),
                  ))
              : null,
        ),
      ],
    );
  }
}

class _CashCollectSheet extends StatefulWidget {
  const _CashCollectSheet({required this.courierId, required this.name, required this.cash});
  final int courierId;
  final String name;
  final CourierCash cash;

  @override
  State<_CashCollectSheet> createState() => _CashCollectSheetState();
}

class _CashCollectSheetState extends State<_CashCollectSheet> with _Busy {
  late final _received = TextEditingController(text: widget.cash.total.toStringAsFixed(0));
  final _note = TextEditingController();

  @override
  void dispose() {
    _received.dispose();
    _note.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final cash = widget.cash;
    final received = double.tryParse(_received.text.trim()) ?? -1;
    final gap = cash.total - received;
    return OpsSheetBody(
      title: tr(context, 'استلام العهدة من ${widget.name}', 'Collect cash from ${widget.name}'),
      icon: Icons.payments_outlined,
      iconTone: OpsTone.warning,
      children: [
        OpsCard(
          child: Column(children: [
            for (final m in cash.byMerchant) _line(m.name, m.amount),
            _line(tr(context, 'رسوم التوصيل (التطبيق)', 'Delivery fees (app)'), cash.app),
            const Divider(),
            _line(tr(context, 'المطلوب تسليمه', 'Total due'), cash.total, bold: true),
          ]),
        ),
        OpsField(
          label: tr(context, 'المبلغ اللي استلمته فعلًا', 'Amount actually received'),
          controller: _received,
          keyboardType: const TextInputType.numberWithOptions(decimal: true),
          suffix: tr(context, 'ج', 'EGP'),
          required: true,
          onChanged: (_) => setState(() {}),
        ),
        if (received >= 0 && gap > 0.009)
          OpsNote(tr(context, 'الفرق ${money(gap)} هيفضل على المندوب.', 'The difference ${money(gap)} stays on the courier.'), tone: OpsTone.warning),
        OpsField(label: tr(context, 'ملاحظة (اختياري)', 'Note (optional)'), controller: _note, maxLines: 2),
        OpsNote(tr(context, 'بعد التأكيد العهدة بتتنقل لـ «عهدة معايا» عندك والمندوب بيوصله إشعار.',
            'After confirming, the cash moves to "custody with me" and the courier is notified.')),
      ],
      actions: [
        OpsButton(
          label: tr(context, 'تأكيد الاستلام', 'Confirm receipt'),
          busy: busy,
          onPressed: received > 0 && received <= cash.total + 0.009 && !busy
              ? () => submit(() => perform(context, csRepo.collectCash(widget.courierId, received: received, note: _note.text.trim())))
              : null,
        ),
      ],
    );
  }

  Widget _line(String label, double amount, {bool bold = false}) => Padding(
        padding: const EdgeInsets.symmetric(vertical: 3),
        child: Row(children: [
          Expanded(child: Text(label, style: TextStyle(color: bold ? AppColors.ink : AppColors.textSecondary, fontWeight: bold ? FontWeight.w800 : FontWeight.w500))),
          Text(money(amount), style: TextStyle(color: AppColors.ink, fontWeight: bold ? FontWeight.w800 : FontWeight.w600)),
        ]),
      );
}
