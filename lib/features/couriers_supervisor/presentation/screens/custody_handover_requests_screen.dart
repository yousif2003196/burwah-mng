import 'package:flutter/material.dart';

import 'package:barwah_app/core/state/remote_cubit.dart';
import 'package:barwah_app/core/theme/app_colors.dart';
import 'package:barwah_app/core/widgets/ops_ui.dart';
import 'package:barwah_app/features/couriers_supervisor/domain/entities/couriers_entities.dart';
import 'package:barwah_app/features/couriers_supervisor/presentation/widgets/cs_common.dart';

/// Custody the couriers want to hand over: each courier sends a request from
/// the app with the amount, the supervisor meets him, then confirms the amount
/// he actually received (it leaves the courier's custody and is added to
/// "custody collected from couriers") or rejects it with a reason.
/// Two tabs: waiting for confirmation, and past requests.
class CustodyHandoverRequestsScreen extends StatefulWidget {
  const CustodyHandoverRequestsScreen({super.key});

  @override
  State<CustodyHandoverRequestsScreen> createState() => _CustodyHandoverRequestsScreenState();
}

class _CustodyHandoverRequestsScreenState extends State<CustodyHandoverRequestsScreen> {
  static const _statuses = ['pending', 'history'];
  late final _cubit = RemoteCubit<HandoverRequestsPage>(() => csRepo.handoverRequests(status: _statuses[0]))..load();
  int _tab = 0;

  @override
  void dispose() {
    _cubit.close();
    super.dispose();
  }

  void _switchTab(int tab) {
    if (tab == _tab) return;
    setState(() => _tab = tab);
    _cubit.reloadWith(() => csRepo.handoverRequests(status: _statuses[tab]));
  }

  Future<void> _confirm(CourierHandoverRequest r) async {
    final ok = await showOpsSheet<bool>(context, (_) => _ConfirmHandoverSheet(request: r));
    if (ok == true) _cubit.load();
  }

  Future<void> _reject(CourierHandoverRequest r) async {
    final ok = await showOpsSheet<bool>(context, (_) => _RejectHandoverSheet(request: r));
    if (ok == true) _cubit.load();
  }

  @override
  Widget build(BuildContext context) {
    return OpsPage(
      title: tr(context, 'استلام العهدة من المناديب', 'Custody from couriers'),
      subtitle: tr(context, 'أكّد اللي استلمته فعلًا ويتضاف لعهدتك', 'Confirm what you received; it joins your custody'),
      body: OpsRemoteList<HandoverRequestsPage>(
        cubit: _cubit,
        header: [
          OpsSegmented(
            labels: [tr(context, 'مستني تأكيدك', 'Waiting'), tr(context, 'اللي فات', 'History')],
            index: _tab,
            onChanged: _switchTab,
          ),
        ],
        builder: (context, page) => [
          if (_tab == 0 && page.pendingCount > 0)
            OpsCard(
              dark: true,
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(tr(context, 'مستني تسليمه ليك', 'Waiting to be handed to you'), style: TextStyle(color: onDarkMuted, fontSize: 12.5)),
                Text(money(page.pendingAmount), style: TextStyle(color: onDark, fontSize: 24, fontWeight: FontWeight.w800)),
                Text(tr(context, 'من ${page.pendingCount} طلب', 'From ${page.pendingCount} requests'),
                    style: TextStyle(color: onDarkMuted, fontSize: 12)),
              ]),
            ),
          if (page.items.isEmpty)
            OpsEmpty(
              icon: Icons.payments_outlined,
              text: _tab == 0
                  ? tr(context, 'مفيش طلبات تسليم عهدة مستنياك دلوقتي', 'No hand-over requests waiting')
                  : tr(context, 'لسه مفيش طلبات قديمة', 'No past requests yet'),
            ),
          for (final r in page.items)
            _RequestCard(
              request: r,
              onConfirm: r.isPending ? () => _confirm(r) : null,
              onReject: r.isPending ? () => _reject(r) : null,
            ),
        ],
      ),
    );
  }
}

class _RequestCard extends StatelessWidget {
  const _RequestCard({required this.request, this.onConfirm, this.onReject});

  final CourierHandoverRequest request;
  final VoidCallback? onConfirm;
  final VoidCallback? onReject;

  @override
  Widget build(BuildContext context) {
    final r = request;
    final cash = r.cashInHand;
    return OpsCard(
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          OpsAvatar(name: r.courierName, image: r.courierImage),
          const SizedBox(width: 10),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(r.courierName, style: TextStyle(fontWeight: FontWeight.w800, color: AppColors.ink)),
              Text([r.courierPhone, ago(context, r.createdAt)].where((s) => s.isNotEmpty).join(' · '),
                  style: TextStyle(fontSize: 12, color: AppColors.textSecondary)),
            ]),
          ),
          Column(crossAxisAlignment: CrossAxisAlignment.end, children: [
            Text(money(r.amount, decimals: true), style: TextStyle(fontWeight: FontWeight.w800, fontSize: 16, color: AppColors.ink)),
            const SizedBox(height: 4),
            _StatusBadge(status: r.status),
          ]),
        ]),
        if (r.note.isNotEmpty) ...[
          const SizedBox(height: 8),
          OpsNote(tr(context, 'ملاحظة المندوب: ${r.note}', 'Courier note: ${r.note}'), margin: EdgeInsets.zero),
        ],
        if (r.status == 'rejected' && r.rejectReason.isNotEmpty) ...[
          const SizedBox(height: 6),
          Text(tr(context, 'سبب الرفض: ${r.rejectReason}', 'Reason: ${r.rejectReason}'),
              style: TextStyle(fontSize: 12, color: AppColors.danger)),
        ],
        if (cash != null) ...[
          const SizedBox(height: 8),
          Text(
            tr(context, 'العهدة معاه دلوقتي: ${money(cash, decimals: true)}', 'Custody with him now: ${money(cash, decimals: true)}'),
            style: TextStyle(fontSize: 12, color: AppColors.textSecondary),
          ),
          if (cash + 0.009 < r.amount)
            Padding(
              padding: const EdgeInsets.only(top: 6),
              child: OpsNote(
                tr(context, 'الطلب أكبر من العهدة اللي معاه دلوقتي (جزء منها اتسلّم قبل كده).',
                    'The request is more than his custody now (part was already collected).'),
                tone: OpsTone.warning,
                margin: EdgeInsets.zero,
              ),
            ),
        ],
        if (onConfirm != null || onReject != null) ...[
          const SizedBox(height: 10),
          OpsButtonRow(children: [
            OpsButton(label: tr(context, 'استلمت · أكّد', 'Received · confirm'), icon: Icons.check_circle_outline, onPressed: onConfirm),
            OpsButton(label: tr(context, 'رفض', 'Reject'), kind: OpsButtonKind.outline, onPressed: onReject),
          ]),
        ],
      ]),
    );
  }
}

class _StatusBadge extends StatelessWidget {
  const _StatusBadge({required this.status});
  final String status;

  @override
  Widget build(BuildContext context) => OpsBadge(
        switch (status) {
          'confirmed' => tr(context, 'اتأكّد', 'Confirmed'),
          'rejected' => tr(context, 'اترفض', 'Rejected'),
          'cancelled' => tr(context, 'المندوب لغاه', 'Cancelled'),
          _ => tr(context, 'مستني تأكيدك', 'Waiting'),
        },
        tone: switch (status) {
          'confirmed' => OpsTone.success,
          'rejected' => OpsTone.danger,
          'cancelled' => OpsTone.neutral,
          _ => OpsTone.warning,
        },
      );
}

class _ConfirmHandoverSheet extends StatefulWidget {
  const _ConfirmHandoverSheet({required this.request});
  final CourierHandoverRequest request;

  @override
  State<_ConfirmHandoverSheet> createState() => _ConfirmHandoverSheetState();
}

class _ConfirmHandoverSheetState extends State<_ConfirmHandoverSheet> {
  late final double _max = widget.request.cashInHand ?? widget.request.amount;
  late final _received = TextEditingController(
    text: _plain(widget.request.amount < _max ? widget.request.amount : _max),
  );
  final _note = TextEditingController();
  bool _busy = false;

  static String _plain(double v) => v == v.roundToDouble() ? v.toStringAsFixed(0) : v.toStringAsFixed(2);

  @override
  void dispose() {
    _received.dispose();
    _note.dispose();
    super.dispose();
  }

  Future<void> _submit(double received) async {
    setState(() => _busy = true);
    final ok = await perform(
      context,
      csRepo.confirmHandover(widget.request.id, received: received, note: _note.text.trim()),
    );
    if (!mounted) return;
    setState(() => _busy = false);
    if (ok) Navigator.of(context).pop(true);
  }

  @override
  Widget build(BuildContext context) {
    final r = widget.request;
    final received = double.tryParse(_received.text.trim().replaceAll(',', '.')) ?? -1;
    final gap = r.amount - received;
    final valid = received > 0 && received <= _max + 0.009;
    return OpsSheetBody(
      title: tr(context, 'استلام العهدة من ${r.courierName}', 'Collect custody from ${r.courierName}'),
      subtitle: tr(context, 'طلب ${money(r.amount, decimals: true)}', 'Requested ${money(r.amount, decimals: true)}'),
      icon: Icons.payments_outlined,
      iconTone: OpsTone.warning,
      children: [
        if (r.cashInHand != null)
          OpsCard(
            child: Column(children: [
              _line(tr(context, 'فلوس التجار', 'Merchants'), r.merchantsAmount ?? 0),
              _line(tr(context, 'رسوم التوصيل (التطبيق)', 'Delivery fees (app)'), r.appAmount ?? 0),
              const Divider(),
              _line(tr(context, 'العهدة معاه دلوقتي', 'Custody with him now'), r.cashInHand!, bold: true),
            ]),
          ),
        OpsField(
          label: tr(context, 'المبلغ اللي استلمته فعلًا', 'Amount actually received'),
          controller: _received,
          keyboardType: const TextInputType.numberWithOptions(decimal: true),
          suffix: tr(context, 'ج', 'EGP'),
          required: true,
          onChanged: (_) => setState(() {}),
          errorText: received > _max + 0.009
              ? tr(context, 'أكبر من العهدة اللي معاه (${money(_max, decimals: true)})',
                  'More than his custody (${money(_max, decimals: true)})')
              : null,
        ),
        if (received > 0 && gap > 0.009)
          OpsNote(
              tr(context, 'الفرق ${money(gap, decimals: true)} هيفضل على المندوب.',
                  'The difference ${money(gap, decimals: true)} stays on the courier.'),
              tone: OpsTone.warning),
        OpsField(label: tr(context, 'ملاحظة (اختياري)', 'Note (optional)'), controller: _note, maxLines: 2),
        OpsNote(tr(context, 'بعد التأكيد المبلغ بيتشال من عهدة المندوب ويتضاف لـ «عهدة معايا من المناديب»، والمندوب بيوصله إشعار.',
            'After confirming, the amount leaves the courier\'s custody and joins "custody collected from couriers"; the courier is notified.')),
      ],
      actions: [
        OpsButton(
          label: tr(context, 'تأكيد الاستلام', 'Confirm receipt'),
          busy: _busy,
          onPressed: valid && !_busy ? () => _submit(received) : null,
        ),
      ],
    );
  }

  Widget _line(String label, double amount, {bool bold = false}) => Padding(
        padding: const EdgeInsets.symmetric(vertical: 3),
        child: Row(children: [
          Expanded(
            child: Text(label,
                style:
                    TextStyle(color: bold ? AppColors.ink : AppColors.textSecondary, fontWeight: bold ? FontWeight.w800 : FontWeight.w500)),
          ),
          Text(money(amount, decimals: true), style: TextStyle(color: AppColors.ink, fontWeight: bold ? FontWeight.w800 : FontWeight.w600)),
        ]),
      );
}

class _RejectHandoverSheet extends StatefulWidget {
  const _RejectHandoverSheet({required this.request});
  final CourierHandoverRequest request;

  @override
  State<_RejectHandoverSheet> createState() => _RejectHandoverSheetState();
}

class _RejectHandoverSheetState extends State<_RejectHandoverSheet> {
  final _reason = TextEditingController();
  bool _busy = false;

  @override
  void dispose() {
    _reason.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    setState(() => _busy = true);
    final ok = await perform(context, csRepo.rejectHandover(widget.request.id, _reason.text.trim()));
    if (!mounted) return;
    setState(() => _busy = false);
    if (ok) Navigator.of(context).pop(true);
  }

  @override
  Widget build(BuildContext context) {
    final valid = _reason.text.trim().length >= 3;
    return OpsSheetBody(
      title: tr(context, 'رفض طلب التسليم', 'Reject hand-over'),
      subtitle: tr(context, '${widget.request.courierName} · ${money(widget.request.amount, decimals: true)}',
          '${widget.request.courierName} · ${money(widget.request.amount, decimals: true)}'),
      icon: Icons.block_outlined,
      iconTone: OpsTone.danger,
      children: [
        OpsField(
          label: tr(context, 'السبب', 'Reason'),
          controller: _reason,
          maxLines: 3,
          required: true,
          hint: tr(context, 'مثلًا: ما اتقابلناش، أو المبلغ مش مظبوط', 'e.g. we didn\'t meet, or the amount is wrong'),
          onChanged: (_) => setState(() {}),
        ),
        OpsNote(tr(context, 'العهدة هتفضل على المندوب، والسبب هيوصله.', 'The custody stays with the courier; he gets the reason.')),
      ],
      actions: [
        OpsButton(
          label: tr(context, 'رفض', 'Reject'),
          kind: OpsButtonKind.danger,
          busy: _busy,
          onPressed: valid && !_busy ? _submit : null,
        ),
      ],
    );
  }
}
