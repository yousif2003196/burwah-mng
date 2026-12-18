import 'package:flutter/material.dart';

import 'package:barwah_app/core/network/json_read.dart';
import 'package:barwah_app/core/network/ops_api.dart';
import 'package:barwah_app/core/theme/app_colors.dart';
import 'package:barwah_app/core/widgets/notice_focus.dart';
import 'package:barwah_app/core/widgets/ops_ui.dart';
import 'package:barwah_app/features/finance/data/datasources/finance_controls_api.dart';
import 'package:barwah_app/features/finance/presentation/screens/platform_wallet_screen.dart' show platformMoney;
import 'package:barwah_app/features/finance/presentation/widgets/finance_controls_sheets.dart';

/// الحاجات اللي محتاجة موافقة الأدمن (`api/FinanceControls/approvals`):
/// تسوية رصيد، سحب فوق الحد، إلغاء مصروف.
/// - [mine] = true: طلبات المشرف المالي نفسه وحالتها (ويقدر يسحب اللي لسه مستني).
/// - [mine] = false: طابور الأدمن، يوافق أو يرفض بسبب.
class FinanceApprovalsScreen extends StatefulWidget {
  const FinanceApprovalsScreen({super.key, this.mine = false, this.embedded = false, this.focusId});

  final bool mine;
  final bool embedded;

  /// The request a notification pointed at: it comes first and is outlined.
  final int? focusId;

  @override
  State<FinanceApprovalsScreen> createState() => _FinanceApprovalsScreenState();
}

class _FinanceApprovalsScreenState extends State<FinanceApprovalsScreen> {
  static const _statuses = ['pending', 'approved', 'rejected', 'all'];

  // From a notification: every status, so the decided one shows too.
  late int _status = widget.focusId != null ? 3 : 0;
  List<Map<String, dynamic>> _items = const [];
  bool _loading = true;
  String? _error;
  final _busy = <int>{};

  final _api = FinanceControlsApi();

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    final r = await OpsApi.guard(() => _api.approvals(status: _statuses[_status], mine: widget.mine));
    if (!mounted) return;
    r.fold(
      (f) => setState(() {
        _error = f.message;
        _loading = false;
      }),
      (d) => setState(() {
        _items = focusFirst(d, widget.focusId, (a) => a.integer('id'));
        _loading = false;
      }),
    );
  }

  Future<void> _run(Map<String, dynamic> a, Future<OpsResult> Function() call) async {
    final id = a.integer('id');
    setState(() => _busy.add(id));
    final done = await runFinanceCall(context, call);
    if (!mounted) return;
    setState(() => _busy.remove(id));
    if (done != null) _load();
  }

  Future<void> _approve(Map<String, dynamic> a) async {
    final note = await showReasonSheet(
      context,
      title: tr(context, 'موافقة', 'Approve'),
      subtitle: '${a.str('title')} · ${platformMoney(a.dbl('amount'))} ${tr(context, 'ج.م', 'EGP')}',
      note: tr(context, 'الموافقة بتنفّذ العملية على طول. ملاحظة اختيارية.', 'Approving executes it right away. Note is optional.'),
      confirmLabel: tr(context, 'وافق ونفّذ', 'Approve & execute'),
      danger: false,
      required: false,
    );
    if (note == null || !mounted) return;
    await _run(a, () => _api.approve(a.integer('id'), note: note.isEmpty ? null : note));
  }

  Future<void> _reject(Map<String, dynamic> a) async {
    final note = await showReasonSheet(
      context,
      title: tr(context, 'رفض', 'Reject'),
      subtitle: a.str('title'),
      note: tr(context, 'السبب بيوصل للمشرف المالي.', 'The reason is sent to the requester.'),
      confirmLabel: tr(context, 'رفض', 'Reject'),
    );
    if (note == null || !mounted) return;
    await _run(a, () => _api.reject(a.integer('id'), note));
  }

  Future<void> _withdraw(Map<String, dynamic> a) => _run(a, () => _api.withdrawApproval(a.integer('id')));

  @override
  Widget build(BuildContext context) {
    return opsPageOrBody(
      embedded: widget.embedded,
      title: widget.mine ? tr(context, 'طلباتي عند الأدمن', 'My requests to admin') : tr(context, 'موافقات المالية', 'Finance approvals'),
      subtitle: widget.mine
          ? tr(context, 'تسويات، سحوبات فوق الحد، إلغاء مصروفات', 'Adjustments, large withdrawals, voids')
          : tr(context, 'حاجات مستنية قرارك', 'Waiting for your decision'),
      body: RefreshIndicator(
        onRefresh: _load,
        child: ListView(
          physics: const AlwaysScrollableScrollPhysics(),
          padding: EdgeInsets.fromLTRB(14, 12, 14, widget.embedded ? kOpsBottomGap : 32),
          children: [
            OpsSegmented(
              labels: [
                tr(context, 'مستني', 'Pending'),
                tr(context, 'اتوافق', 'Approved'),
                tr(context, 'اترفض', 'Rejected'),
                tr(context, 'الكل', 'All'),
              ],
              index: _status,
              onChanged: (i) {
                setState(() => _status = i);
                _load();
              },
            ),
            if (_loading)
              const Padding(padding: EdgeInsets.all(40), child: Center(child: CircularProgressIndicator()))
            else if (_error != null)
              OpsErrorView(message: _error!, onRetry: _load)
            else if (_items.isEmpty)
              OpsEmpty(text: tr(context, 'مفيش طلبات هنا', 'Nothing here'), icon: Icons.verified_outlined)
            else
              for (final a in _items) _card(a),
          ],
        ),
      ),
    );
  }

  Widget _card(Map<String, dynamic> a) {
    final busy = _busy.contains(a.integer('id'));
    final amount = a.dbl('amount');
    final kind = a.str('kind');
    final at = a.date('requestedAt')?.toLocal();
    final status = a.str('status');
    return OpsCard(
      focused: widget.focusId != null && a.integer('id') == widget.focusId,
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          OpsBadge(a.str('kindLabel'), tone: kind == 'adjustment' ? OpsTone.info : OpsTone.warning),
          const Spacer(),
          OpsBadge(
            switch (status) {
              'pending' => tr(context, 'مستني', 'Pending'),
              'approved' => tr(context, 'اتوافق', 'Approved'),
              'withdrawn' => tr(context, 'اتسحب', 'Withdrawn'),
              _ => tr(context, 'اترفض', 'Rejected'),
            },
            tone: switch (status) {
              'pending' => OpsTone.warning,
              'approved' => OpsTone.success,
              'withdrawn' => OpsTone.neutral,
              _ => OpsTone.danger,
            },
          ),
        ]),
        const SizedBox(height: 8),
        Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Expanded(
            child: Text(a.str('title'), style: TextStyle(fontWeight: FontWeight.w800, color: AppColors.ink)),
          ),
          Text(
            '${kind == 'adjustment' && amount > 0 ? '+' : ''}${platformMoney(amount)} ${tr(context, 'ج.م', 'EGP')}',
            style: TextStyle(
              fontSize: 16,
              fontWeight: FontWeight.w900,
              color: kind == 'adjustment' && amount > 0 ? AppColors.successDark : AppColors.dangerDark,
            ),
          ),
        ]),
        const SizedBox(height: 6),
        if (a.str('userName').isNotEmpty) OpsInfo(tr(context, 'الحساب', 'Account'), '${a.str('userName')} #${a.integer('userId')}'),
        if (a.str('category').isNotEmpty) OpsInfo(tr(context, 'التصنيف', 'Category'), a.str('category')),
        if (a.str('reference').isNotEmpty) OpsInfo(tr(context, 'المرجع', 'Reference'), a.str('reference')),
        if (a.str('transferRef').isNotEmpty) OpsInfo(tr(context, 'رقم التحويل', 'Transfer ref'), a.str('transferRef')),
        if (a.str('reason').isNotEmpty) OpsInfo(tr(context, 'السبب', 'Reason'), a.str('reason')),
        OpsInfo(
          tr(context, 'طلبه', 'Requested by'),
          [a.str('requestedBy'), if (at != null) '${at.year}/${at.month}/${at.day} ${at.hour.toString().padLeft(2, '0')}:${at.minute.toString().padLeft(2, '0')}']
              .where((x) => x.isNotEmpty)
              .join(' · '),
        ),
        if (a.str('decidedBy').isNotEmpty)
          OpsInfo(tr(context, 'القرار', 'Decision'), [a.str('decidedBy'), a.str('decisionNote')].where((x) => x.isNotEmpty).join(' · ')),
        if (a.flag('canDecide')) ...[
          const SizedBox(height: 10),
          OpsButtonRow(children: [
            OpsButton(label: tr(context, 'رفض', 'Reject'), kind: OpsButtonKind.danger, onPressed: busy ? null : () => _reject(a)),
            OpsButton(label: tr(context, 'وافق ونفّذ', 'Approve'), busy: busy, onPressed: busy ? null : () => _approve(a)),
          ]),
        ] else if (a.flag('canWithdraw')) ...[
          const SizedBox(height: 10),
          OpsButton(
            label: tr(context, 'اسحب الطلب', 'Withdraw request'),
            kind: OpsButtonKind.outline,
            busy: busy,
            onPressed: busy ? null : () => _withdraw(a),
          ),
        ],
      ]),
    );
  }
}
