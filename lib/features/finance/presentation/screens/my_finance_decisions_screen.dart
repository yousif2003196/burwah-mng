import 'package:flutter/material.dart';

import 'package:barwah_app/core/network/json_read.dart';
import 'package:barwah_app/core/network/ops_api.dart';
import 'package:barwah_app/core/theme/app_colors.dart';
import 'package:barwah_app/core/widgets/notice_focus.dart';
import 'package:barwah_app/core/widgets/ops_ui.dart';
import 'package:barwah_app/features/finance/data/datasources/finance_controls_api.dart';
import 'package:barwah_app/features/finance/presentation/screens/platform_wallet_screen.dart' show platformMoney;
import 'package:barwah_app/features/finance/presentation/widgets/finance_controls_sheets.dart';

/// قراراتي المالية (`api/FinanceControls/my-finance-requests`): التعويضات والاستردادات وصرف أرباح
/// الكابتن اللي المدير التنفيذي أو المشرف طلّعها، وحالتها عند المالية. اللي المالية رجّعته
/// بسبب يتعدّل ويتبعت تاني.
class MyFinanceDecisionsScreen extends StatefulWidget {
  const MyFinanceDecisionsScreen({super.key, this.focusId});

  /// The request a notification pointed at: it comes first and is outlined.
  final int? focusId;

  @override
  State<MyFinanceDecisionsScreen> createState() => _MyFinanceDecisionsScreenState();
}

class _MyFinanceDecisionsScreenState extends State<MyFinanceDecisionsScreen> {
  static const _statuses = <int?>[0, 2, 1, null];

  final _api = FinanceControlsApi();
  // From a notification: every status, so the executed or returned one shows.
  late int _tab = widget.focusId != null ? 3 : 0;
  List<Map<String, dynamic>> _items = const [];
  bool _loading = true;
  String? _error;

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
    final r = await OpsApi.guard(() => _api.myFinanceRequests(status: _statuses[_tab]));
    if (!mounted) return;
    r.fold(
      (f) => setState(() {
        _error = f.message;
        _loading = false;
      }),
      (d) => setState(() {
        _items = focusFirst(d, widget.focusId, (r) => r.integer('id'));
        _loading = false;
      }),
    );
  }

  Future<void> _resubmit(Map<String, dynamic> r) async {
    final done = await showOpsSheet<bool>(context, (_) => _ResubmitSheet(request: r));
    if (done == true && mounted) _load();
  }

  @override
  Widget build(BuildContext context) => OpsPage(
        title: tr(context, 'قراراتي المالية', 'My finance decisions'),
        subtitle: tr(context, 'تعويضات، استردادات، أرباح كباتن', 'Compensations, refunds, captain payouts'),
        body: RefreshIndicator(
          onRefresh: _load,
          child: ListView(
            physics: const AlwaysScrollableScrollPhysics(),
            padding: const EdgeInsets.fromLTRB(14, 12, 14, 32),
            children: [
              OpsSegmented(
                labels: [
                  tr(context, 'عند المالية', 'Pending'),
                  tr(context, 'رجعت لي', 'Returned'),
                  tr(context, 'اتنفذت', 'Executed'),
                  tr(context, 'الكل', 'All'),
                ],
                index: _tab,
                onChanged: (i) {
                  setState(() => _tab = i);
                  _load();
                },
              ),
              if (_loading)
                const Padding(padding: EdgeInsets.all(40), child: Center(child: CircularProgressIndicator()))
              else if (_error != null)
                OpsErrorView(message: _error!, onRetry: _load)
              else if (_items.isEmpty)
                OpsEmpty(text: tr(context, 'مفيش قرارات هنا', 'Nothing here'), icon: Icons.gavel_outlined)
              else
                for (final r in _items) _card(r),
            ],
          ),
        ),
      );

  Widget _card(Map<String, dynamic> r) {
    final status = r.integer('status');
    final at = r.date('createdAt')?.toLocal();
    return OpsCard(
      focused: widget.focusId != null && r.integer('id') == widget.focusId,
      borderColor: status == 2 ? AppColors.dangerBorder : null,
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          OpsBadge(r.str('kindLabel'), tone: OpsTone.info),
          const Spacer(),
          OpsBadge(
            switch (status) {
              0 => tr(context, 'عند المالية', 'Pending'),
              1 => tr(context, 'اتنفذ', 'Executed'),
              _ => tr(context, 'رجع لك', 'Returned'),
            },
            tone: switch (status) {
              0 => OpsTone.warning,
              1 => OpsTone.success,
              _ => OpsTone.danger,
            },
          ),
        ]),
        const SizedBox(height: 8),
        Row(children: [
          Expanded(child: Text(r.str('title'), style: TextStyle(fontWeight: FontWeight.w800, color: AppColors.ink))),
          Text(
            r.flag('amountComputedOnExecute')
                ? tr(context, 'بيتحسب وقت التنفيذ', 'Computed on execute')
                : '${platformMoney(r.dbl('amount'))} ${tr(context, 'ج.م', 'EGP')}',
            style: TextStyle(fontWeight: FontWeight.w900, color: AppColors.ink),
          ),
        ]),
        const SizedBox(height: 6),
        if (r.str('beneficiaryName').isNotEmpty) OpsInfo(tr(context, 'المستفيد', 'Beneficiary'), r.str('beneficiaryName')),
        if (r.str('reference').isNotEmpty) OpsInfo(tr(context, 'المرجع', 'Reference'), r.str('reference')),
        if (r.str('note').isNotEmpty) OpsInfo(tr(context, 'ملاحظتك', 'Your note'), r.str('note')),
        if (at != null) OpsInfo(tr(context, 'اتطلب', 'Requested'), '${at.year}/${at.month}/${at.day}'),
        if (r.str('reviewNote').isNotEmpty)
          OpsNote(tr(context, 'رد المالية: ${r.str('reviewNote')}', 'Finance: ${r.str('reviewNote')}'),
              tone: status == 2 ? OpsTone.danger : OpsTone.info),
        if (r.flag('canResubmit')) ...[
          const SizedBox(height: 8),
          OpsButton(label: tr(context, 'عدّل وابعت تاني', 'Edit & resubmit'), onPressed: () => _resubmit(r)),
        ],
      ]),
    );
  }
}

class _ResubmitSheet extends StatefulWidget {
  const _ResubmitSheet({required this.request});

  final Map<String, dynamic> request;

  @override
  State<_ResubmitSheet> createState() => _ResubmitSheetState();
}

class _ResubmitSheetState extends State<_ResubmitSheet> {
  late final _amount = TextEditingController(
      text: widget.request.flag('amountComputedOnExecute') ? '' : widget.request.dbl('amount').toStringAsFixed(0));
  final _note = TextEditingController();
  bool _busy = false;

  @override
  void dispose() {
    _amount.dispose();
    _note.dispose();
    super.dispose();
  }

  Future<void> _send() async {
    final fixed = widget.request.flag('amountComputedOnExecute');
    final amount = fixed ? null : parseMoney(_amount.text);
    if (!fixed && (amount == null || amount <= 0)) {
      ScaffoldMessenger.maybeOf(context)?.showSnackBar(SnackBar(content: Text(tr(context, 'اكتب المبلغ', 'Enter the amount'))));
      return;
    }
    setState(() => _busy = true);
    final done = await runFinanceCall(
      context,
      () => FinanceControlsApi().resubmit(widget.request.integer('id'), amount: amount, note: _note.text.trim()),
    );
    if (!mounted) return;
    setState(() => _busy = false);
    if (done != null) Navigator.pop(context, true);
  }

  @override
  Widget build(BuildContext context) => OpsSheetBody(
        title: tr(context, 'إعادة إرسال القرار', 'Resubmit decision'),
        subtitle: widget.request.str('title'),
        icon: Icons.replay,
        children: [
          if (widget.request.str('reviewNote').isNotEmpty)
            OpsNote(tr(context, 'المالية رجّعته: ${widget.request.str('reviewNote')}', 'Returned: ${widget.request.str('reviewNote')}'),
                tone: OpsTone.warning),
          if (!widget.request.flag('amountComputedOnExecute')) ...[
            OpsField(
              controller: _amount,
              label: tr(context, 'المبلغ (ج.م)', 'Amount (EGP)'),
              keyboardType: const TextInputType.numberWithOptions(decimal: true),
            ),
            const SizedBox(height: 10),
          ],
          OpsField(
            controller: _note,
            label: tr(context, 'إيه اللي اتعدّل؟ (بيوصل للمالية)', 'What changed? (sent to finance)'),
            maxLines: 3,
            required: true,
            onChanged: (_) => setState(() {}),
          ),
        ],
        actions: [
          OpsButton(
            label: tr(context, 'ابعت للمالية', 'Send to finance'),
            busy: _busy,
            onPressed: _busy || _note.text.trim().length < 3 ? null : _send,
          ),
        ],
      );
}
