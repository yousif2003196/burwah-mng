import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'package:barwah_app/core/di/injection_container.dart';
import 'package:barwah_app/core/network/json_read.dart';
import 'package:barwah_app/core/network/ops_api.dart';
import 'package:barwah_app/core/theme/app_colors.dart';
import 'package:barwah_app/core/widgets/ops_ui.dart';
import 'package:barwah_app/features/finance/presentation/screens/platform_wallet_screen.dart' show platformMoney;

/// طابور الصرف الموحّد (`GET api/FinancialSupervisor/payouts`):
/// - طلبات السحب من المحافظ (عملاء، تجار، مناديب، مشرفين): تحويل لبره التطبيق، والتنفيذ برقم التحويل.
/// - قرارات المدير التنفيذي اللي فيها فلوس (تعويض، استرداد أوردر، أرباح كابتن، استرداد باقة):
///   المبلغ بيتضاف لمحفظة صاحبه.
/// كل طلب سحب معاه مؤشرات مراجعة (أول سحب، جهة استلام مشتركة، حساب جديد، رصيد بالسالب).
class PayoutsScreen extends StatefulWidget {
  const PayoutsScreen({super.key, this.type = 'all'});

  /// all / withdrawals / decisions
  final String type;

  @override
  State<PayoutsScreen> createState() => _PayoutsScreenState();
}

class _PayoutsScreenState extends State<PayoutsScreen> {
  static const _path = 'api/FinancialSupervisor/payouts';
  static const _statuses = ['pending', 'done', 'rejected'];
  static const _types = ['all', 'withdrawals', 'decisions'];

  int _status = 0;
  late int _type = _types.contains(widget.type) ? _types.indexOf(widget.type) : 0;
  Map<String, dynamic>? _data;
  bool _loading = true;
  String? _error;
  final _busy = <String>{};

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
    if (!mounted) return;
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

  Future<void> _run(Map<String, dynamic> p, Future<OpsResult> Function() call) async {
    final key = _key(p);
    setState(() => _busy.add(key));
    final done = await runAction(context, () async {
      final r = await OpsApi.guard(call);
      return r.fold((f) => (ok: false, message: f.message), (s) => (ok: true, message: s.message));
    });
    if (!mounted) return;
    setState(() => _busy.remove(key));
    if (done) _load();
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
              : tr(context, 'المبلغ هيتضاف لمحفظة ${p.str('beneficiary')} على طول', 'The amount is credited to ${p.str('beneficiary')} right away'),
          icon: withdrawal ? Icons.send_to_mobile_outlined : Icons.gavel_outlined,
          iconTone: OpsTone.success,
          children: [
            if (withdrawal) ...[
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
    ref.dispose();
    note.dispose();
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
    final reason = TextEditingController();
    final ok = await showOpsSheet<bool>(
      context,
      (c) => StatefulBuilder(
        builder: (c, setSheet) => OpsSheetBody(
          title: tr(context, 'رفض', 'Reject'),
          subtitle: withdrawal
              ? tr(context, 'المبلغ هيرجع لمحفظة صاحب الطلب، والسبب هيوصله', 'The amount returns to the wallet; the reason is sent')
              : tr(context, 'القرار هيرجع للمدير التنفيذي ياخد إجراء تاني', 'The decision goes back to the executive'),
          icon: Icons.block,
          iconTone: OpsTone.danger,
          children: [
            OpsField(
              controller: reason,
              label: tr(context, 'السبب', 'Reason'),
              maxLines: 3,
              onChanged: (_) => setSheet(() {}),
            ),
          ],
          actions: [
            OpsButton(
              label: tr(context, 'رفض', 'Reject'),
              kind: OpsButtonKind.dangerSolid,
              onPressed: reason.text.trim().isEmpty ? null : () => Navigator.pop(c, true),
            ),
          ],
        ),
      ),
    );
    final text = reason.text.trim();
    reason.dispose();
    if (ok != true || !mounted) return;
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
    final d = _data;
    final items = d?.objs('items') ?? const <Map<String, dynamic>>[];
    return OpsPage(
      title: tr(context, 'طابور الصرف', 'Payouts'),
      subtitle: tr(context, 'سحوبات المحافظ وقرارات المدير التنفيذي', 'Wallet withdrawals and executive decisions'),
      body: RefreshIndicator(
        onRefresh: _load,
        child: ListView(
          physics: const AlwaysScrollableScrollPhysics(),
          padding: const EdgeInsets.fromLTRB(14, 12, 14, 32),
          children: [
            OpsSegmented(
              labels: [tr(context, 'مستني', 'Pending'), tr(context, 'اتنفذ', 'Done'), tr(context, 'اترفض', 'Rejected')],
              index: _status,
              onChanged: (i) {
                setState(() => _status = i);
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
      ),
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
    return OpsCard(
      borderColor: flags.isNotEmpty && _status == 0 ? AppColors.warningBorder : null,
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Wrap(spacing: 6, runSpacing: 4, children: [
                OpsBadge(withdrawal ? tr(context, 'سحب', 'Withdrawal') : p.str('title'),
                    tone: withdrawal ? OpsTone.info : OpsTone.warning),
                OpsBadge(kindOf),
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
          OpsInfo(tr(context, 'الطريقة', 'Method'), _method(p.str('method'))),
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
        if (_status == 0) ...[
          const SizedBox(height: 10),
          OpsButtonRow(children: [
            OpsButton(label: tr(context, 'رفض', 'Reject'), kind: OpsButtonKind.danger, onPressed: busy ? null : () => _reject(p)),
            OpsButton(
              label: withdrawal ? tr(context, 'اتحوّل', 'Transferred') : tr(context, 'نفّذ', 'Execute'),
              busy: busy,
              onPressed: busy ? null : () => _execute(p),
            ),
          ]),
        ],
      ]),
    );
  }

  String _method(String key) => switch (key) {
        'cash' || 'vodafone_cash' => tr(context, 'محفظة كاش', 'Cash wallet'),
        'instapay' => tr(context, 'إنستا باي', 'InstaPay'),
        'visa' => tr(context, 'كارت فيزا', 'Visa card'),
        'bank' => tr(context, 'تحويل بنكي', 'Bank transfer'),
        _ => key,
      };
}
