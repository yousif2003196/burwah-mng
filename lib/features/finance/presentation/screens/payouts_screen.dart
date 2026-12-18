import 'package:flutter/material.dart';

import 'package:flutter/services.dart';

import 'package:barwah_app/core/di/injection_container.dart';
import 'package:barwah_app/core/network/json_read.dart';
import 'package:barwah_app/core/network/ops_api.dart';
import 'package:barwah_app/core/theme/app_colors.dart';
import 'package:barwah_app/core/widgets/notice_focus.dart';
import 'package:barwah_app/core/widgets/ops_ui.dart';
import 'package:barwah_app/features/finance/data/datasources/finance_controls_api.dart';
import 'package:barwah_app/features/finance/data/datasources/finance_gate_refs.dart';
import 'package:barwah_app/features/finance/presentation/screens/finance_request_details_screen.dart';
import 'package:barwah_app/features/finance/presentation/screens/platform_wallet_screen.dart' show platformMoney;
import 'package:barwah_app/features/finance/presentation/widgets/finance_controls_sheets.dart';
import 'package:barwah_app/features/finance/presentation/widgets/finance_gate_badge.dart';

/// طابور الصرف الموحّد (`GET api/FinancialSupervisor/payouts`):
/// - طلبات السحب من المحافظ (عملاء، تجار، مناديب، مشرفين): تحويل لبره التطبيق، والتنفيذ برقم التحويل.
/// - قرارات المدير التنفيذي اللي فيها فلوس (تعويض، استرداد أوردر، أرباح كابتن، استرداد باقة):
///   المبلغ بيتضاف لمحفظة صاحبه.
/// كل طلب سحب معاه مؤشرات مراجعة (أول سحب، جهة استلام مشتركة، حساب جديد، رصيد بالسالب)،
/// وتعليق السحب من الحساب، والموافقة التانية للمبالغ فوق الحد، والصرف المجمّع.
class PayoutsScreen extends StatefulWidget {
  const PayoutsScreen({super.key, this.type = 'all', this.embedded = false, this.focusId});

  /// The request a notification pointed at: it comes first and is outlined.
  final int? focusId;

  /// all / withdrawals / decisions
  final String type;

  /// جوه تبويب «الصرف» (من غير AppBar).
  final bool embedded;

  @override
  State<PayoutsScreen> createState() => _PayoutsScreenState();
}

class _PayoutsScreenState extends State<PayoutsScreen>
    with AutomaticKeepAliveClientMixin<PayoutsScreen> {
  @override
  bool get wantKeepAlive => widget.embedded;

  static const _path = 'api/FinancialSupervisor/payouts';
  static const _statuses = ['pending', 'done', 'rejected'];
  static const _types = ['all', 'withdrawals', 'decisions'];

  int _status = 0;
  late int _type = _types.contains(widget.type) ? _types.indexOf(widget.type) : 0;
  Map<String, dynamic>? _data;
  bool _loading = true;
  String? _error;
  final _busy = <String>{};

  /// فلتر الطريقة (للسحوبات): all / cash / instapay / bank.
  static const _methods = ['all', 'cash', 'instapay', 'bank'];
  int _methodFilter = 0;

  /// الصرف المجمّع: اختيار كذا سحب بنفس الطريقة.
  bool _batch = false;
  final _selected = <int>{};

  /// أي سحب فوقه محتاج موافقة الأدمن (0 = مفيش حد).
  double _secondAbove = 0;

  OpsApi get _api => sl<OpsApi>();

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
    final r = await OpsApi.guard(() async =>
        asJson(await _api.get(_path, query: {'status': _statuses[_status], 'type': _types[_type]})));
    final settings = await OpsApi.guard(() => FinanceControlsApi().settings());
    await FinanceGateRefs.refresh();
    if (!mounted) return;
    settings.fold((_) {}, (s) => _secondAbove = s.dbl('secondApprovalAbove'));
    r.fold(
      (f) => setState(() {
        _error = f.message;
        _loading = false;
      }),
      (d) => setState(() {
        _data = d;
        _loading = false;
      }),
    );
  }

  String _key(Map<String, dynamic> p) => '${p.str('source')}:${p.integer('id')}';

  /// طلب بوابة القرارات المالية على البند (صرف/رفض السحب، أو تنفيذ/رفض القرار).
  FinanceGateRef? _gate(Map<String, dynamic> p) => p.str('source') == 'withdrawal'
      ? FinanceGateRefs.forItem('api/Wallet/Admin/Withdrawals/${p.integer('id')}')
      : FinanceGateRefs.forItem('api/FinanceRequests/${p.integer('id')}');

  /// طلب تعليق سحب على صاحب البند مستني الأدمن.
  FinanceGateRef? _holdGate(Map<String, dynamic> p) => FinanceGateRefs.forEndpoint('api/FinanceControls/holds',
      method: 'POST', bodyKey: 'userId', bodyValue: p.integer('beneficiaryId'));

  /// عليه طلب مستني الأدمن أو اتوافق ومستني التنفيذ: مبيدخلش الصرف المجمّع ومحدش يبعت قرار تاني عليه.
  bool _gateOpen(Map<String, dynamic> p) {
    final g = _gate(p);
    return g != null && (g.waiting || g.approved);
  }

  Future<void> _run(Map<String, dynamic> p, Future<OpsResult> Function() call) async {
    final key = _key(p);
    setState(() => _busy.add(key));
    final done = await runFinanceCall(context, call);
    if (!mounted) return;
    setState(() => _busy.remove(key));
    if (done != null) _load();
  }

  Future<void> _hold(Map<String, dynamic> p) async {
    final ok = await showHoldSheet(context, userId: p.integer('beneficiaryId'), name: p.str('beneficiary'));
    if (ok && mounted) _load();
  }

  bool _overLimit(Map<String, dynamic> p) =>
      _secondAbove > 0 && p.str('source') == 'withdrawal' && (p.dblOrNull('gross') ?? p.dbl('amount')) > _secondAbove;

  bool _matchesMethod(Map<String, dynamic> p) {
    if (_methodFilter == 0) return true;
    if (p.str('source') != 'withdrawal') return false;
    final m = p.str('method');
    return switch (_methods[_methodFilter]) {
      'cash' => m == 'cash' || m == 'vodafone_cash',
      final other => m == other,
    };
  }

  /// شيت التحويل (CSV) للطلبات المختارة: بيتنسخ عشان يتلزق في برنامج البنك أو Excel.
  void _copySheet(List<Map<String, dynamic>> rows) {
    final b = StringBuffer('id,name,method,destination,holder,amount\n');
    for (final p in rows) {
      String c(String v) => '"${v.replaceAll('"', '""')}"';
      b.writeln([
        p.integer('id'),
        c(p.str('beneficiary')),
        c(_methodName(p.str('method'))),
        c(p.str('destination')),
        c(p.str('holderName')),
        platformMoney(p.dbl('amount')).replaceAll(',', ''),
      ].join(','));
    }
    Clipboard.setData(ClipboardData(text: b.toString()));
    ScaffoldMessenger.maybeOf(context)?.showSnackBar(SnackBar(
      content: Text(tr(context, 'اتنسخ شيت ${rows.length} تحويل. الزقه في Excel أو برنامج البنك.', 'Copied ${rows.length} rows.')),
    ));
  }

  Future<void> _batchRefs(List<Map<String, dynamic>> rows) async {
    final done = await pushPage<bool>(context, BatchPayoutRefsScreen(rows: rows));
    if (done == true && mounted) {
      setState(() {
        _batch = false;
        _selected.clear();
      });
      _load();
    }
  }

  /// The decision's kind in words: the server's label, or ours for the kinds it may not name yet.
  String _decisionTitle(Map<String, dynamic> p) {
    final title = p.str('title');
    if (title.isNotEmpty && title != 'صرف') return title;
    return switch (p.str('kind')) {
      'order_cancel' => tr(context, 'إلغاء طلب واسترداد', 'Order cancel & refund'),
      'airport_deposit_refund' => tr(context, 'استرداد تأمين رحلة المطار', 'Airport trip deposit refund'),
      'settlement' => tr(context, 'تسوية من المدير التنفيذي', 'Settlement from the executive director'),
      _ => title,
    };
  }

  /// What executing the decision does, shown before confirming.
  String _decisionEffect(Map<String, dynamic> p) {
    final who = p.str('beneficiary');
    final amount = platformMoney(p.dbl('amount'));
    return switch (p.str('kind')) {
      'order_cancel' => p.dbl('amount') > 0
          ? tr(context, 'الطلب هيتلغي ويتبلّغ العميل والمتجر والمندوب، و$amount ج.م ترجع لمحفظة $who',
              "The order is cancelled, everyone is told, and $amount EGP goes back to $who's wallet")
          : tr(context, 'الطلب هيتلغي ويتبلّغ العميل والمتجر والمندوب (مفيش رصيد محفظة يرجع)',
              'The order is cancelled and everyone is told (no wallet money to return)'),
      'airport_deposit_refund' => tr(context, '$amount ج.م من تأمين رحلة المطار هترجع لمحفظة $who',
          "$amount EGP of the airport trip deposit goes back to $who's wallet"),
      'settlement' => tr(context, 'هيروح للأدمن يوافق، وبعد موافقته $amount ج.م هتتضاف لمحفظة $who',
          "Goes to the admin; once approved, $amount EGP is credited to $who"),
      _ => tr(context, 'المبلغ هيتضاف لمحفظة $who على طول', 'The amount is credited to $who right away'),
    };
  }

  Future<void> _execute(Map<String, dynamic> p) async {
    final withdrawal = p.str('source') == 'withdrawal';
    final ref = TextEditingController();
    final note = TextEditingController();
    final ok = await showOpsSheet<bool>(
      context,
      (c) => StatefulBuilder(
        builder: (c, setSheet) => OpsSheetBody(
          title: withdrawal ? tr(context, 'تنفيذ التحويل', 'Mark as transferred') : tr(context, 'تنفيذ القرار', 'Execute decision'),
          subtitle: withdrawal
              ? tr(context, 'حوّل ${platformMoney(p.dbl('amount'))} ج.م الأول، وبعدين اكتب رقم التحويل', 'Transfer ${platformMoney(p.dbl('amount'))} EGP first, then enter the reference')
              : _decisionEffect(p),
          icon: withdrawal ? Icons.send_to_mobile_outlined : Icons.gavel_outlined,
          iconTone: OpsTone.success,
          children: [
            if (withdrawal) ...[
              if (_overLimit(p))
                OpsNote(
                  tr(context, 'المبلغ فوق حد الموافقة التانية (${platformMoney(_secondAbove)} ج.م): لما تأكد، الطلب بيروح للأدمن يوقّع وهو اللي بيقفله. متحوّلش قبل موافقته.',
                      'Above the second-approval limit: the admin signs off before it closes. Do not transfer before.'),
                  tone: OpsTone.warning,
                ),
              _copyRow(c, tr(context, 'جهة الاستلام', 'Destination'), p.str('destination')),
              if (p.str('holderName').isNotEmpty) _copyRow(c, tr(context, 'اسم صاحب الحساب', 'Holder'), p.str('holderName')),
              if (p.str('bankName').isNotEmpty) _copyRow(c, tr(context, 'البنك', 'Bank'), p.str('bankName')),
              _copyRow(c, tr(context, 'المبلغ المطلوب تحويله', 'Amount to send'), platformMoney(p.dbl('amount'))),
              const SizedBox(height: 10),
              OpsField(
                controller: ref,
                label: tr(context, 'رقم التحويل', 'Transfer reference'),
                hint: tr(context, 'رقم العملية من البنك أو المحفظة', 'From the bank or wallet app'),
                onChanged: (_) => setSheet(() {}),
              ),
            ] else ...[
              if (p.flag('amountComputedOnExecute'))
                OpsNote(tr(context, 'أرباح الكابتن بتتحسب من الأوردر وقت التنفيذ.', "The captain's earnings are computed from the order now.")),
              OpsField(controller: note, label: tr(context, 'ملاحظة (اختياري)', 'Note (optional)'), maxLines: 2),
            ],
          ],
          actions: [
            OpsButton(
              label: tr(context, 'تأكيد التنفيذ', 'Confirm'),
              onPressed: withdrawal && ref.text.trim().isEmpty ? null : () => Navigator.pop(c, true),
            ),
          ],
        ),
      ),
    );
    final refText = ref.text.trim();
    final noteText = note.text.trim();
    if (ok != true || !mounted) return;
    final id = p.integer('id');
    await _run(
      p,
      () => withdrawal
          ? _api.post('api/Wallet/Admin/Withdrawals/$id/Approve', {'transferRef': refText})
          : _api.post('api/FinanceRequests/$id/execute', {'note': noteText}),
    );
  }

  Future<void> _reject(Map<String, dynamic> p) async {
    final withdrawal = p.str('source') == 'withdrawal';
    final text = await showReasonSheet(
      context,
      title: tr(context, 'رفض', 'Reject'),
      subtitle: p.str('beneficiary'),
      note: withdrawal
          ? tr(context, 'المبلغ هيرجع لمحفظة صاحب الطلب على طول، والسبب هيوصله.', 'The amount returns to the wallet; the reason is sent.')
          : tr(context, 'القرار هيرجع للمدير التنفيذي يعدّله أو ياخد إجراء تاني.', 'The decision goes back to the executive.'),
      presets: withdrawal ? withdrawalRejectReasons : const ['المبلغ مش مطابق للشكوى', 'مفيش ما يثبت', 'مكرر'],
      confirmLabel: withdrawal ? tr(context, 'ارفض ورجّع المبلغ', 'Reject & refund') : tr(context, 'رجّعه للمدير', 'Return'),
    );
    if (text == null || !mounted) return;
    final id = p.integer('id');
    await _run(
      p,
      () => withdrawal
          ? _api.post('api/Wallet/Admin/Withdrawals/$id/Reject', {'reason': text})
          : _api.post('api/FinanceRequests/$id/reject', {'note': text}),
    );
  }

  Widget _copyRow(BuildContext c, String label, String value) => Padding(
        padding: const EdgeInsets.only(bottom: 6),
        child: Row(children: [
          Expanded(child: OpsInfo(label, value)),
          IconButton(
            tooltip: tr(context, 'نسخ', 'Copy'),
            icon: const Icon(Icons.copy, size: 18),
            onPressed: () {
              Clipboard.setData(ClipboardData(text: value));
              ScaffoldMessenger.maybeOf(c)?.showSnackBar(SnackBar(content: Text(tr(context, 'اتنسخ', 'Copied'))));
            },
          ),
        ]),
      );

  @override
  Widget build(BuildContext context) {
    super.build(context);
    final d = _data;
    final all = d?.objs('items') ?? const <Map<String, dynamic>>[];
    final items = focusFirst(all.where(_matchesMethod).toList(), widget.focusId, (p) => p.integer('id'));
    final batchable =
        items.where((p) => p.str('source') == 'withdrawal' && !p.flag('onHold') && !p.flag('awaitingAdmin') && !_gateOpen(p)).toList();
    final chosen = batchable.where((p) => _selected.contains(p.integer('id'))).toList();
    final list = RefreshIndicator(
        onRefresh: _load,
        child: ListView(
          physics: const AlwaysScrollableScrollPhysics(),
          padding: EdgeInsets.fromLTRB(14, 12, 14, widget.embedded ? kOpsBottomGap : 32),
          children: [
            OpsSegmented(
              labels: [tr(context, 'مستني', 'Pending'), tr(context, 'اتنفذ', 'Done'), tr(context, 'اترفض', 'Rejected')],
              index: _status,
              onChanged: (i) {
                setState(() {
                  _status = i;
                  _batch = false;
                  _selected.clear();
                });
                _load();
              },
            ),
            OpsChips(chips: [
              for (var i = 0; i < 3; i++)
                OpsChipData(
                  [tr(context, 'الكل', 'All'), tr(context, 'سحوبات', 'Withdrawals'), tr(context, 'قرارات', 'Decisions')][i],
                  selected: _type == i,
                  count: d == null ? null : [d.integer('count'), d.integer('withdrawals'), d.integer('decisions')][i],
                  onTap: () {
                    setState(() => _type = i);
                    _load();
                  },
                ),
            ]),
            if (_type != 2)
              OpsChips(chips: [
                for (var i = 0; i < _methods.length; i++)
                  OpsChipData(
                    [tr(context, 'كل الطرق', 'All methods'), tr(context, 'كاش', 'Cash'), tr(context, 'إنستا باي', 'InstaPay'), tr(context, 'بنكي', 'Bank')][i],
                    selected: _methodFilter == i,
                    onTap: () => setState(() {
                      _methodFilter = i;
                      _selected.clear();
                    }),
                  ),
              ]),
            if (_status == 0 && _type != 2 && batchable.length > 1)
              OpsCard(
                padding: const EdgeInsets.all(12),
                borderColor: _batch ? AppColors.info : null,
                onTap: () => setState(() {
                  _batch = !_batch;
                  _selected.clear();
                }),
                child: Row(children: [
                  Icon(_batch ? Icons.close : Icons.playlist_add_check, color: AppColors.info),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Text(_batch ? tr(context, 'قفل الصرف المجمّع', 'Close batch payout') : tr(context, 'صرف مجمّع', 'Batch payout'),
                          style: TextStyle(fontWeight: FontWeight.w800, color: AppColors.ink)),
                      Text(
                        _methodFilter == 0
                            ? tr(context, 'اختار طريقة الأول (كاش، إنستا باي، بنكي)، وبعدين حدد الطلبات وانسخ الشيت للبنك.', 'Pick a method first, then select requests.')
                            : tr(context, 'حدد كذا سحب، انسخ الشيت للبنك، وبعدين سجّل أرقام التحويلات مرة واحدة.', 'Select, copy the sheet, then enter all references.'),
                        style: TextStyle(fontSize: 12, color: AppColors.textSecondary),
                      ),
                    ]),
                  ),
                ]),
              ),
            if (_batch) ...[
              OpsNote(tr(context, 'اتحدد ${chosen.length} طلب بإجمالي ${platformMoney(chosen.fold<double>(0, (s, p) => s + p.dbl('amount')))} ج.م',
                  '${chosen.length} selected')),
              OpsButtonRow(children: [
                OpsButton(
                  label: tr(context, 'انسخ شيت التحويل', 'Copy sheet'),
                  kind: OpsButtonKind.outline,
                  icon: Icons.copy,
                  onPressed: chosen.isEmpty ? null : () => _copySheet(chosen),
                ),
                OpsButton(
                  label: tr(context, 'سجّل الأرقام', 'Enter references'),
                  icon: Icons.fact_check_outlined,
                  onPressed: chosen.isEmpty || _methodFilter == 0 ? null : () => _batchRefs(chosen),
                ),
              ]),
              const SizedBox(height: 12),
            ],
            if (_loading && d == null)
              const Padding(padding: EdgeInsets.all(40), child: Center(child: CircularProgressIndicator()))
            else if (d == null)
              OpsErrorView(message: _error ?? tr(context, 'تعذر التحميل', 'Could not load'), onRetry: _load)
            else ...[
              if (_status == 0 && items.isNotEmpty)
                OpsNote(tr(context, '${items.length} طلب بإجمالي ${platformMoney(d.dbl('amount'))} ج.م. الأقدم الأول.',
                    '${items.length} requests, ${platformMoney(d.dbl('amount'))} EGP. Oldest first.')),
              if (items.isEmpty)
                OpsEmpty(text: tr(context, 'مفيش طلبات هنا', 'Nothing here'), icon: Icons.task_alt)
              else
                for (final p in items) _card(p),
            ],
          ],
        ),
      );
    return opsPageOrBody(
      embedded: widget.embedded,
      title: tr(context, 'طابور الصرف', 'Payouts'),
      subtitle: tr(context, 'سحوبات المحافظ وقرارات المدير التنفيذي', 'Wallet withdrawals and executive decisions'),
      body: list,
    );
  }

  Widget _card(Map<String, dynamic> p) {
    final withdrawal = p.str('source') == 'withdrawal';
    final busy = _busy.contains(_key(p));
    final flags = p.strs('flags');
    final at = p.date('createdAt')?.toLocal();
    final hours = at == null ? 0 : DateTime.now().difference(at).inHours;
    final kindOf = switch (p.str('accountKind')) {
      'merchants' => tr(context, 'تاجر', 'Merchant'),
      'couriers' => tr(context, 'مندوب', 'Courier'),
      'staff' => tr(context, 'مشرف', 'Staff'),
      _ => tr(context, 'عميل', 'Customer'),
    };
    final onHold = p.flag('onHold');
    final awaiting = p.flag('awaitingAdmin');
    final gate = _status == 0 ? _gate(p) : null;
    final holdGate = _status == 0 && withdrawal ? _holdGate(p) : null;
    final gateOpen = gate != null && (gate.waiting || gate.approved);
    final selectable = _batch && withdrawal && !onHold && !awaiting && !gateOpen;
    final selected = _selected.contains(p.integer('id'));
    return OpsCard(
      focused: widget.focusId != null && p.integer('id') == widget.focusId,
      borderColor: selected
          ? AppColors.info
          : onHold
              ? AppColors.dangerBorder
              : flags.isNotEmpty && _status == 0
                  ? AppColors.warningBorder
                  : null,
      onTap: selectable
          ? () => setState(() => selected ? _selected.remove(p.integer('id')) : _selected.add(p.integer('id')))
          : null,
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          if (selectable) ...[
            Icon(selected ? Icons.check_box : Icons.check_box_outline_blank, color: selected ? AppColors.info : AppColors.textMuted),
            const SizedBox(width: 8),
          ],
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Wrap(spacing: 6, runSpacing: 4, children: [
                OpsBadge(withdrawal ? tr(context, 'سحب', 'Withdrawal') : _decisionTitle(p),
                    tone: withdrawal ? OpsTone.info : OpsTone.warning),
                OpsBadge(kindOf),
                if (onHold && _status == 0) OpsBadge(tr(context, 'السحب متعلّق', 'On hold'), tone: OpsTone.danger, icon: Icons.pause_circle_outline),
                if (awaiting) OpsBadge(tr(context, 'مستني موافقة الأدمن', 'Awaiting admin'), tone: OpsTone.info, icon: Icons.verified_user_outlined),
                if (!awaiting && _overLimit(p) && _status == 0) OpsBadge(tr(context, 'فوق الحد', 'Above limit'), tone: OpsTone.warning),
                if (gate != null) FinanceGateChip(gate: gate, onChanged: _load),
                if (holdGate != null && !holdGate.rejected)
                  InkWell(
                    onTap: () => openFinanceGateRequest(context, holdGate.id, onChanged: _load),
                    child: OpsBadge(tr(context, 'تعليق السحب مستني الأدمن', 'Hold waiting for admin'), tone: OpsTone.info, icon: Icons.pause_circle_outline),
                  ),
              ]),
              const SizedBox(height: 6),
              Text(p.str('beneficiary'), style: TextStyle(fontWeight: FontWeight.w800, color: AppColors.ink)),
              if (p.str('phone').isNotEmpty) Text(p.str('phone'), style: TextStyle(fontSize: 12, color: AppColors.textSecondary)),
            ]),
          ),
          Column(crossAxisAlignment: CrossAxisAlignment.end, children: [
            Text(
              p.flag('amountComputedOnExecute') ? tr(context, 'وقت التنفيذ', 'On execute') : '${platformMoney(p.dbl('amount'))} ${tr(context, 'ج.م', 'EGP')}',
              style: TextStyle(fontSize: 17, fontWeight: FontWeight.w900, color: AppColors.ink),
            ),
            if (withdrawal && p.dbl('fee') > 0)
              Text(tr(context, 'رسوم ${platformMoney(p.dbl('fee'))}', 'Fee ${platformMoney(p.dbl('fee'))}'),
                  style: TextStyle(fontSize: 11.5, color: AppColors.textMuted)),
          ]),
        ]),
        const SizedBox(height: 8),
        if (withdrawal) ...[
          OpsInfo(tr(context, 'الطريقة', 'Method'), _methodName(p.str('method'))),
          OpsInfo(tr(context, 'جهة الاستلام', 'Destination'),
              [p.str('destination'), p.str('holderName'), p.str('bankName')].where((x) => x.isNotEmpty).join(' · ')),
          if (_status == 0)
            OpsInfo(
              tr(context, 'مراجعة', 'Review'),
              tr(context,
                  'رصيده بعد الحجز ${platformMoney(p.dbl('balance'))} · سحب ${p.integer('withdrawals30Days')} مرة آخر 30 يوم (${platformMoney(p.dbl('withdrawn30Days'))}) · عمر الحساب ${p.integer('accountAgeDays')} يوم',
                  'Balance ${platformMoney(p.dbl('balance'))} · ${p.integer('withdrawals30Days')} withdrawals in 30d (${platformMoney(p.dbl('withdrawn30Days'))}) · account ${p.integer('accountAgeDays')}d old'),
            ),
          if (p.str('transferRef').isNotEmpty) OpsInfo(tr(context, 'رقم التحويل', 'Reference'), p.str('transferRef')),
        ] else ...[
          if (p.str('subtitle').isNotEmpty) OpsInfo(tr(context, 'التفاصيل', 'Details'), p.str('subtitle')),
          if (p.str('reference').isNotEmpty) OpsInfo(tr(context, 'المرجع', 'Reference'), p.str('reference')),
          if (p.str('requestedBy').isNotEmpty) OpsInfo(tr(context, 'قرار من', 'Decided by'), p.str('requestedBy')),
          Align(
            alignment: AlignmentDirectional.centerStart,
            child: TextButton.icon(
              onPressed: () => pushPage<void>(context, FinanceRequestDetailsScreen(id: p.integer('id'))),
              icon: const Icon(Icons.fact_check_outlined, size: 18),
              label: Text(tr(context, 'راجع الطلب بالكامل', 'Full review')),
            ),
          ),
        ],
        if (p.str('note').isNotEmpty) OpsInfo(tr(context, 'ملاحظة', 'Note'), p.str('note')),
        if (at != null)
          Text(
            _status == 0
                ? (hours >= 24
                    ? tr(context, 'مستني من ${hours ~/ 24} يوم', 'Waiting ${hours ~/ 24}d')
                    : tr(context, 'مستني من $hours ساعة', 'Waiting ${hours}h'))
                : '${at.year}/${at.month}/${at.day}',
            style: TextStyle(
              fontSize: 11.5,
              fontWeight: FontWeight.w700,
              color: _status == 0 && hours >= 24 ? AppColors.dangerDark : AppColors.textMuted,
            ),
          ),
        if (flags.isNotEmpty && _status == 0) ...[
          const SizedBox(height: 6),
          Wrap(spacing: 6, runSpacing: 4, children: [
            for (final f in flags) OpsBadge(f, tone: OpsTone.warning, icon: Icons.warning_amber_rounded),
          ]),
        ],
        if (_status == 0 && !_batch) ...[
          const SizedBox(height: 10),
          if (awaiting)
            OpsNote(tr(context, 'اتبعت للأدمن يوقّع لأن المبلغ فوق الحد. بيتقفل لما يوافق، أو ترفضه انت.', 'Sent to the admin for a second signature.'),
                margin: const EdgeInsets.only(bottom: 8)),
          if (onHold)
            OpsNote(tr(context, 'السحب من الحساب ده متعلّق. فك التعليق من كشف الحساب الأول، أو ارفض الطلب.', 'Lift the hold from the statement first, or reject.'),
                tone: OpsTone.danger, margin: const EdgeInsets.only(bottom: 8)),
          if (gate != null && gate.waiting)
            OpsNote(
                tr(context, 'قرارك على الطلب ده («${gate.title}») مستني موافقة الأدمن، ولسه ما اتنفذش. تابعه أو الغيه من الشارة.',
                    'Your decision is waiting for the admin and has not run yet.'),
                margin: const EdgeInsets.only(bottom: 8)),
          if (gate != null && gate.approved)
            OpsButton(
              label: tr(context, 'الأدمن وافق – نفّذ «${gate.title}»', 'Admin approved – run «${gate.title}»'),
              icon: Icons.play_circle_outline,
              onPressed: () => openFinanceGateRequest(context, gate.id, onChanged: _load),
            )
          else if (!gateOpen)
          OpsButtonRow(
            flex: withdrawal ? const [1, 1, 2] : null,
            children: [
              OpsButton(label: tr(context, 'رفض', 'Reject'), kind: OpsButtonKind.danger, onPressed: busy ? null : () => _reject(p)),
              if (withdrawal)
                OpsButton(
                  label: tr(context, 'علّق', 'Hold'),
                  kind: OpsButtonKind.outline,
                  onPressed: busy || onHold ? null : () => _hold(p),
                ),
              OpsButton(
                label: withdrawal ? tr(context, 'اتحوّل', 'Transferred') : tr(context, 'نفّذ', 'Execute'),
                busy: busy,
                onPressed: busy || onHold || awaiting ? null : () => _execute(p),
              ),
            ],
          ),
        ],
      ]),
    );
  }

  String _methodName(String key) => switch (key) {
        'cash' || 'vodafone_cash' => tr(context, 'محفظة كاش', 'Cash wallet'),
        'instapay' => tr(context, 'إنستا باي', 'InstaPay'),
        'visa' => tr(context, 'كارت فيزا', 'Visa card'),
        'bank' => tr(context, 'تحويل بنكي', 'Bank transfer'),
        _ => key,
      };
}


/// الصرف المجمّع، الخطوة الأخيرة: رقم التحويل لكل طلب، وبعدين بيتنفذوا واحد واحد.
/// اللي رقمه فاضي بيفضل مستني ومحدش بيتقفل غلط.
class BatchPayoutRefsScreen extends StatefulWidget {
  const BatchPayoutRefsScreen({super.key, required this.rows});
  final List<Map<String, dynamic>> rows;

  @override
  State<BatchPayoutRefsScreen> createState() => _BatchPayoutRefsScreenState();
}

class _BatchPayoutRefsScreenState extends State<BatchPayoutRefsScreen> {
  late final Map<int, TextEditingController> _refs = {
    for (final p in widget.rows) p.integer('id'): TextEditingController(),
  };
  final _result = <int, String>{};
  final _done = <int>{};

  /// اتبعتت للأدمن ومستنية موافقته (لسه ما اتقفلتش).
  final _sent = <int>{};
  bool _busy = false;

  @override
  void dispose() {
    for (final c in _refs.values) {
      c.dispose();
    }
    super.dispose();
  }

  Future<void> _submit() async {
    setState(() => _busy = true);
    final api = sl<OpsApi>();
    for (final p in widget.rows) {
      final id = p.integer('id');
      final ref = _refs[id]!.text.trim();
      if (ref.isEmpty || _done.contains(id) || _sent.contains(id)) continue;
      final r = await OpsApi.guard(() => api.post('api/Wallet/Admin/Withdrawals/$id/Approve', {'transferRef': ref}));
      if (!mounted) return;
      setState(() => r.fold((f) => _result[id] = f.message, (s) {
            (isPendingApproval(s) ? _sent : _done).add(id);
            _result[id] = s.message;
          }));
    }
    if (_sent.isNotEmpty) await FinanceGateRefs.refresh();
    if (!mounted) return;
    setState(() => _busy = false);
    // اللي اتبعت للأدمن لسه ما اتقفلش، بس مش "فاضل" كمان (مايتبعتش تاني).
    final left = widget.rows.length - _done.length - _sent.length;
    final sentNote = _sent.isEmpty ? '' : tr(context, '، و${_sent.length} اتبعتوا للأدمن ومستنيين موافقته', ', ${_sent.length} sent to the admin');
    ScaffoldMessenger.maybeOf(context)?.showSnackBar(SnackBar(
      backgroundColor: left > 0 ? AppColors.warning : (_sent.isEmpty ? AppColors.success : AppColors.info),
      content: Text(left == 0 && _sent.isEmpty
          ? tr(context, 'اتقفلوا كلهم', 'All done')
          : tr(context, 'اتقفل ${_done.length}$sentNote، وفاضل $left (رقم ناقص أو رد من السيرفر)', '${_done.length} done$sentNote, $left left')),
    ));
    if (left == 0) Navigator.of(context).pop(true);
  }

  @override
  Widget build(BuildContext context) {
    final total = widget.rows.fold<double>(0, (s, p) => s + p.dbl('amount'));
    return PopScope(
      canPop: !_busy,
      onPopInvokedWithResult: (didPop, _) {},
      child: OpsPage(
        title: tr(context, 'أرقام التحويلات', 'Transfer references'),
        subtitle: tr(context, '${widget.rows.length} طلب · ${platformMoney(total)} ج.م', '${widget.rows.length} · ${platformMoney(total)} EGP'),
        body: ListView(
          padding: const EdgeInsets.fromLTRB(14, 12, 14, 32),
          children: [
            OpsNote(tr(context, 'اكتب رقم العملية جنب كل طلب حوّلته. اللي رقمه فاضي مش هيتقفل.', 'Enter each reference; empty ones stay pending.')),
            for (final p in widget.rows)
              OpsCard(
                borderColor: _done.contains(p.integer('id'))
                    ? AppColors.successBorder
                    : _sent.contains(p.integer('id'))
                        ? AppColors.info
                    : _result.containsKey(p.integer('id'))
                        ? AppColors.dangerBorder
                        : null,
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Row(children: [
                    Expanded(child: Text(p.str('beneficiary'), style: TextStyle(fontWeight: FontWeight.w800, color: AppColors.ink))),
                    Text('${platformMoney(p.dbl('amount'))} ${tr(context, 'ج.م', 'EGP')}', style: TextStyle(fontWeight: FontWeight.w900, color: AppColors.ink)),
                  ]),
                  CopyRow(tr(context, 'جهة الاستلام', 'Destination'), p.str('destination')),
                  OpsField(
                    controller: _refs[p.integer('id')],
                    label: tr(context, 'رقم التحويل', 'Reference'),
                    readOnly: _done.contains(p.integer('id')) || _sent.contains(p.integer('id')),
                  ),
                  if (_result[p.integer('id')] case final msg?)
                    Padding(
                      padding: const EdgeInsets.only(top: 6),
                      child: Text(msg,
                          style: TextStyle(
                              fontSize: 12,
                              color: _done.contains(p.integer('id'))
                                  ? AppColors.successDark
                                  : _sent.contains(p.integer('id'))
                                      ? AppColors.info
                                      : AppColors.dangerDark)),
                    ),
                ]),
              ),
            OpsButton(label: tr(context, 'تأكيد: اتحوّلوا', 'Confirm transfers'), busy: _busy, onPressed: _busy ? null : _submit),
          ],
        ),
      ),
    );
  }
}
