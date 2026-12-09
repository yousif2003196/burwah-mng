import 'package:flutter/material.dart';

import 'package:barwah_app/core/di/injection_container.dart';
import 'package:barwah_app/core/network/json_read.dart';
import 'package:barwah_app/core/network/ops_api.dart';
import 'package:barwah_app/core/theme/app_colors.dart';
import 'package:barwah_app/core/widgets/ops_ui.dart';
import 'package:barwah_app/features/finance/data/datasources/finance_gate_refs.dart';
import 'package:barwah_app/features/finance/presentation/screens/platform_wallet_screen.dart' show platformMoney;
import 'package:barwah_app/features/finance/presentation/widgets/finance_controls_sheets.dart';
import 'package:barwah_app/features/finance/presentation/widgets/finance_gate_badge.dart';

/// اعتراضات العملاء على الخدمات (الفلوس المحجوزة): `GET api/ServiceDisputes?status=open|closed`.
/// القرار `POST api/ServiceDisputes/{id}/decide`:
/// - provider: الفلوس تتصرف للمقدم.
/// - refund: كل المحجوز يرجع للعميل والطلب يتلغي.
/// - split: جزء يرجع للعميل والباقي للمقدم.
/// متاح لمشرف الخدمات، المدير التنفيذي، والأدمن.
class ServiceDisputesScreen extends StatefulWidget {
  const ServiceDisputesScreen({super.key});

  @override
  State<ServiceDisputesScreen> createState() => _ServiceDisputesScreenState();
}

class _ServiceDisputesScreenState extends State<ServiceDisputesScreen> {
  int _tab = 0;
  List<Map<String, dynamic>> _rows = const [];
  int _open = 0;
  String? _error;
  bool _loading = true;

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
    final r = await OpsApi.guard(() async => asJson(await _api.get('api/ServiceDisputes', query: {'status': _tab == 0 ? 'open' : 'closed'})));
    await FinanceGateRefs.refresh();
    if (!mounted) return;
    r.fold(
      (f) => setState(() {
        _error = f.message;
        _loading = false;
      }),
      (d) => setState(() {
        _rows = d.objs('items');
        _open = d.obj('counts').integer('open');
        _loading = false;
      }),
    );
  }

  Future<void> _decide(Map<String, dynamic> row) async {
    final result = await showOpsSheet<_Decision>(context, (_) => _DecideSheet(row: row));
    if (result == null || !mounted) return;
    final done = await runFinanceCall(
      context,
      () => _api.post('api/ServiceDisputes/${row.integer('id')}/decide', {
        'decision': result.decision,
        if (result.refund != null) 'refundAmount': result.refund,
        'note': result.note,
      }),
    );
    if (done != null && mounted) _load();
  }

  @override
  Widget build(BuildContext context) {
    return OpsPage(
      title: tr(context, 'اعتراضات الخدمات', 'Service disputes'),
      subtitle: tr(context, 'فلوس محجوزة لحد ما تقرر مين ياخدها', 'Held money waiting for your decision'),
      body: RefreshIndicator(
        onRefresh: _load,
        child: ListView(
          physics: const AlwaysScrollableScrollPhysics(),
          padding: const EdgeInsets.fromLTRB(14, 12, 14, 32),
          children: [
            OpsSegmented(
              labels: [
                tr(context, 'مفتوحة${_open > 0 ? ' ($_open)' : ''}', 'Open${_open > 0 ? ' ($_open)' : ''}'),
                tr(context, 'اتقفلت', 'Closed'),
              ],
              index: _tab,
              onChanged: (i) {
                setState(() => _tab = i);
                _load();
              },
            ),
            const SizedBox(height: 12),
            if (_loading && _rows.isEmpty)
              const Padding(padding: EdgeInsets.all(40), child: Center(child: CircularProgressIndicator()))
            else if (_error != null && _rows.isEmpty)
              OpsErrorView(message: _error!, onRetry: _load)
            else if (_rows.isEmpty)
              OpsEmpty(
                text: _tab == 0
                    ? tr(context, 'مفيش اعتراضات مفتوحة', 'No open disputes')
                    : tr(context, 'مفيش اعتراضات اتقفلت', 'No closed disputes'),
                icon: Icons.gavel_outlined,
              )
            else
              for (final r in _rows) _card(r),
          ],
        ),
      ),
    );
  }

  Widget _card(Map<String, dynamic> r) {
    final open = r.str('status') == 'open';
    final gate = open ? FinanceGateRefs.forItem('api/ServiceDisputes/${r.integer('id')}') : null;
    final tone = switch (r.str('status')) {
      'open' => OpsTone.warning,
      'provider' => OpsTone.success,
      'refund' => OpsTone.danger,
      'split' => OpsTone.info,
      _ => OpsTone.neutral,
    };
    return OpsCard(
      borderColor: open ? AppColors.warning : null,
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          Expanded(
            child: Text(r.str('service', tr(context, 'خدمة', 'Service')),
                style: TextStyle(fontWeight: FontWeight.w900, color: AppColors.ink)),
          ),
          OpsBadge(r.str('statusLabel', r.str('status')), tone: tone),
        ]),
        if (gate != null) Padding(padding: const EdgeInsets.only(top: 6), child: FinanceGateChip(gate: gate, onChanged: _load)),
        const SizedBox(height: 6),
        OpsInfo(tr(context, 'المحجوز', 'Held'), '${platformMoney(r.dbl('heldAmount'))} ج.م'),
        OpsInfo(tr(context, 'العميل', 'Customer'), r.str('customer', '-')),
        OpsInfo(tr(context, 'مقدم الخدمة', 'Provider'), r.str('provider', '-')),
        if (r.str('city').isNotEmpty) OpsInfo(tr(context, 'المدينة', 'City'), r.str('city')),
        OpsInfo(tr(context, 'اتفتح', 'Opened'), _when(r.date('createdAt'))),
        const SizedBox(height: 6),
        OpsNote(tr(context, 'سبب العميل: ${r.str('reason')}', 'Customer reason: ${r.str('reason')}'), tone: OpsTone.warning),
        if (!open) ...[
          if (r.dblOrNull('refundAmount') != null)
            OpsInfo(tr(context, 'رجع للعميل', 'Refunded'), '${platformMoney(r.dbl('refundAmount'))} ج.م'),
          if (r.str('decisionNote').isNotEmpty) OpsInfo(tr(context, 'ملاحظة القرار', 'Decision note'), r.str('decisionNote')),
          if (r.str('decidedBy').isNotEmpty) OpsInfo(tr(context, 'قرار', 'Decided by'), r.str('decidedBy')),
          OpsInfo(tr(context, 'اتقفل', 'Closed'), _when(r.date('decidedAt'))),
        ] else
          FinanceGateItemActions(
            gate: gate,
            onChanged: _load,
            child: OpsButton(
              label: tr(context, 'اتخذ قرار', 'Decide'),
              kind: OpsButtonKind.warning,
              onPressed: () => _decide(r),
            ),
          ),
      ]),
    );
  }
}

String _when(DateTime? d) {
  if (d == null) return '-';
  final l = d.toLocal();
  String two(int n) => n.toString().padLeft(2, '0');
  return '${l.year}/${two(l.month)}/${two(l.day)} ${two(l.hour)}:${two(l.minute)}';
}

class _Decision {
  const _Decision(this.decision, this.note, [this.refund]);
  final String decision;
  final String note;
  final double? refund;
}

class _DecideSheet extends StatefulWidget {
  const _DecideSheet({required this.row});
  final Map<String, dynamic> row;

  @override
  State<_DecideSheet> createState() => _DecideSheetState();
}

class _DecideSheetState extends State<_DecideSheet> {
  final _note = TextEditingController();
  final _refund = TextEditingController();
  int _choice = 0;

  static const _keys = ['provider', 'refund', 'split'];

  @override
  void dispose() {
    _note.dispose();
    _refund.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final held = widget.row.dbl('heldAmount');
    final refund = parseMoney(_refund.text);
    final splitOk = refund != null && refund > 0 && refund < held;
    final ok = _note.text.trim().length >= 3 && (_choice != 2 || splitOk);
    return OpsSheetBody(
      title: tr(context, 'قرار الاعتراض', 'Dispute decision'),
      subtitle: tr(context, 'المحجوز ${platformMoney(held)} ج.م', 'Held ${platformMoney(held)} EGP'),
      icon: Icons.gavel_outlined,
      iconTone: OpsTone.warning,
      children: [
        OpsSegmented(
          labels: [
            tr(context, 'للمقدم', 'To provider'),
            tr(context, 'رجّع للعميل', 'Refund'),
            tr(context, 'قسمة', 'Split'),
          ],
          index: _choice,
          onChanged: (i) => setState(() => _choice = i),
        ),
        const SizedBox(height: 10),
        OpsNote(switch (_choice) {
          0 => tr(context, 'المبلغ كله يتصرف لمقدم الخدمة والطلب يتقفل مكتمل.', 'All of it is paid to the provider.'),
          1 => tr(context, 'المبلغ كله يرجع محفظة العميل والطلب يتلغي.', 'All of it goes back to the customer; the request is cancelled.'),
          _ => tr(context, 'اكتب اللي يرجع للعميل، والباقي يتصرف للمقدم.', 'Enter the refund; the rest goes to the provider.'),
        }),
        if (_choice == 2) ...[
          OpsField(
            controller: _refund,
            label: tr(context, 'يرجع للعميل (ج.م)', 'Refund to customer (EGP)'),
            keyboardType: const TextInputType.numberWithOptions(decimal: true),
            onChanged: (_) => setState(() {}),
            errorText: _refund.text.isNotEmpty && !splitOk
                ? tr(context, 'لازم أكبر من صفر وأقل من ${platformMoney(held)}', 'Must be above 0 and below the held amount')
                : null,
          ),
          const SizedBox(height: 10),
        ],
        OpsField(
          controller: _note,
          label: tr(context, 'سبب القرار (بيوصل للطرفين)', 'Reason (sent to both sides)'),
          maxLines: 3,
          required: true,
          onChanged: (_) => setState(() {}),
        ),
      ],
      actions: [
        OpsButton(
          label: tr(context, 'تأكيد القرار', 'Confirm'),
          kind: _choice == 1 ? OpsButtonKind.danger : OpsButtonKind.primary,
          onPressed: ok
              ? () => Navigator.pop(context, _Decision(_keys[_choice], _note.text.trim(), _choice == 2 ? refund : null))
              : null,
        ),
      ],
    );
  }
}
