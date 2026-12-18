import 'package:flutter/material.dart';

import 'package:barwah_app/core/di/injection_container.dart';
import 'package:barwah_app/core/network/json_read.dart';
import 'package:barwah_app/core/network/ops_api.dart';
import 'package:barwah_app/core/theme/app_colors.dart';
import 'package:barwah_app/core/widgets/notice_focus.dart';
import 'package:barwah_app/core/widgets/ops_ui.dart';
import 'package:barwah_app/features/couriers_supervisor/presentation/widgets/doc_viewer.dart';
import 'package:barwah_app/features/finance/data/datasources/finance_gate_refs.dart';
import 'package:barwah_app/features/finance/presentation/widgets/finance_controls_sheets.dart';
import 'package:barwah_app/features/finance/presentation/widgets/finance_gate_badge.dart';

/// طلبات شحن المحافظ (إيداعات العملاء والتجار): المشرف المالي بيراجع إيصال التحويل
/// ورقم العملية ويوافق (الرصيد بيتضاف بعد خصم رسوم الطريقة، والرسوم بتدخل محفظة التطبيق)
/// أو يرفض بسبب بيوصل لصاحب الطلب.
class WalletTopUpsScreen extends StatefulWidget {
  const WalletTopUpsScreen({super.key, this.embedded = false, this.focusId});

  /// The request a notification pointed at: it comes first and is outlined.
  final int? focusId;

  /// جوه تبويب «الوارد» (من غير AppBar).
  final bool embedded;

  @override
  State<WalletTopUpsScreen> createState() => _WalletTopUpsScreenState();
}

class _WalletTopUpsScreenState extends State<WalletTopUpsScreen> {
  static const _base = 'api/Wallet/Admin/TopUps';

  int _tab = 0; // 0 مستني، 1 اتقبل، 2 اترفض
  List<Map<String, dynamic>> _items = const [];
  bool _loading = true;
  String? _error;
  final _busy = <int>{};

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
    final r = await OpsApi.guard(() async => await _api.get(_base, query: {'status': _tab}));
    await FinanceGateRefs.refresh();
    if (!mounted) return;
    r.fold(
      (f) => setState(() {
        _error = f.message;
        _loading = false;
      }),
      (d) => setState(() {
        _items = focusFirst([for (final x in (d is List ? d : const [])) if (x is Map) Map<String, dynamic>.from(x)],
            widget.focusId, (x) => x.integer('id'));
        _loading = false;
      }),
    );
  }

  Future<void> _approve(Map<String, dynamic> t) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (c) => AlertDialog(
        title: Text(tr(context, 'اعتماد الشحن', 'Approve top-up')),
        content: Text(tr(
          context,
          'اتأكدت إن ${_money(t.dbl('amount'))} ج.م وصلت فعلًا برقم العملية ${t.str('referenceNumber')}؟ الرصيد هيتضاف لمحفظة ${t.str('userName')} على طول.',
          'Confirm ${_money(t.dbl('amount'))} EGP arrived with reference ${t.str('referenceNumber')}? It is credited to ${t.str('userName')} right away.',
        )),
        actions: [
          TextButton(onPressed: () => Navigator.pop(c, false), child: Text(tr(context, 'رجوع', 'Back'))),
          FilledButton(onPressed: () => Navigator.pop(c, true), child: Text(tr(context, 'اعتماد', 'Approve'))),
        ],
      ),
    );
    if (ok != true || !mounted) return;
    await _act(t.integer('id'), () => _api.post('$_base/${t.integer('id')}/Approve'));
  }

  Future<void> _reject(Map<String, dynamic> t) async {
    final text = await showReasonSheet(
      context,
      title: tr(context, 'رفض الشحن', 'Reject top-up'),
      subtitle: '${t.str('userName')} · ${_money(t.dbl('amount'))} ${tr(context, 'ج.م', 'EGP')}',
      note: tr(context, 'السبب بيوصل لصاحب الطلب.', 'The reason is sent to the user.'),
      presets: topUpRejectReasons,
      confirmLabel: tr(context, 'رفض', 'Reject'),
      danger: true,
    );
    if (text == null || !mounted) return;
    await _act(t.integer('id'), () => _api.post('$_base/${t.integer('id')}/Reject', {'reason': text}));
  }

  Future<void> _act(int id, Future<OpsResult> Function() call) async {
    setState(() => _busy.add(id));
    // لو اتبعت للأدمن (pendingApproval) الطلب بيفضل مستني وبيتعلّم عليه، مش بيتشال.
    final done = await runFinanceCall(context, call);
    if (!mounted) return;
    setState(() => _busy.remove(id));
    if (done != null) _load();
  }

  @override
  Widget build(BuildContext context) {
    final total = _items.fold<double>(0, (s, t) => s + t.dbl('amount'));
    return opsPageOrBody(
      embedded: widget.embedded,
      title: tr(context, 'طلبات شحن المحافظ', 'Wallet top-ups'),
      subtitle: tr(context, 'إيداعات العملاء والتجار مستنية موافقتك', 'Deposits waiting for your approval'),
      body: RefreshIndicator(
        onRefresh: _load,
        child: ListView(
          physics: const AlwaysScrollableScrollPhysics(),
          padding: EdgeInsets.fromLTRB(14, 12, 14, widget.embedded ? kOpsBottomGap : 32),
          children: [
            OpsSegmented(
              labels: [tr(context, 'مستنية', 'Pending'), tr(context, 'اتقبلت', 'Approved'), tr(context, 'اترفضت', 'Rejected')],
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
              OpsEmpty(text: tr(context, 'مفيش طلبات هنا', 'Nothing here'), icon: Icons.account_balance_outlined)
            else ...[
              if (_tab == 0)
                OpsNote(tr(context, '${_items.length} طلب بإجمالي ${_money(total)} ج.م. راجع الإيصال ورقم العملية في كشف البنك/المحفظة قبل الاعتماد.',
                    '${_items.length} requests, ${_money(total)} EGP total. Check each receipt against the bank statement first.')),
              for (final t in _items) _card(t),
            ],
          ],
        ),
      ),
    );
  }

  Widget _card(Map<String, dynamic> t) {
    final id = t.integer('id');
    final busy = _busy.contains(id);
    final proof = t.str('proofImageUrl');
    final created = t.date('createdAt')?.toLocal();
    final gate = _tab == 0 ? FinanceGateRefs.forItem('$_base/$id') : null;
    return OpsCard(
      focused: widget.focusId != null && id == widget.focusId,
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(t.str('userName', tr(context, 'مستخدم', 'User')), style: TextStyle(fontWeight: FontWeight.w800, color: AppColors.ink)),
              if (t.str('phone').isNotEmpty) Text(t.str('phone'), style: TextStyle(fontSize: 12, color: AppColors.textSecondary)),
            ]),
          ),
          Text('${_money(t.dbl('amount'))} ${tr(context, 'ج.م', 'EGP')}',
              style: TextStyle(fontSize: 17, fontWeight: FontWeight.w900, color: AppColors.successDark)),
        ]),
        if (gate != null) Padding(padding: const EdgeInsets.only(top: 6), child: FinanceGateChip(gate: gate, onChanged: _load)),
        const SizedBox(height: 8),
        OpsInfo(tr(context, 'الطريقة', 'Method'), t.str('method')),
        OpsInfo(tr(context, 'رقم العملية', 'Reference'), t.str('referenceNumber')),
        if (created != null)
          OpsInfo(tr(context, 'وقت الطلب', 'Requested'),
              '${created.year}/${created.month}/${created.day} ${created.hour.toString().padLeft(2, '0')}:${created.minute.toString().padLeft(2, '0')}'),
        if (t.str('rejectReason').isNotEmpty) OpsInfo(tr(context, 'سبب الرفض', 'Reason'), t.str('rejectReason')),
        if (proof.isNotEmpty) ...[
          const SizedBox(height: 8),
          InkWell(
            onTap: () => openDocument(context, proof, tr(context, 'إيصال التحويل', 'Transfer receipt')),
            borderRadius: BorderRadius.circular(12),
            child: ClipRRect(
              borderRadius: BorderRadius.circular(12),
              child: Image.network(
                proof,
                height: 160,
                width: double.infinity,
                fit: BoxFit.cover,
                errorBuilder: (_, __, ___) => Container(
                  height: 60,
                  alignment: Alignment.center,
                  color: AppColors.surfaceMuted,
                  child: Text(tr(context, 'افتح الإيصال', 'Open receipt')),
                ),
              ),
            ),
          ),
        ],
        if (_tab == 0) ...[
          const SizedBox(height: 10),
          FinanceGateItemActions(
            gate: gate,
            onChanged: _load,
            child: OpsButtonRow(children: [
              OpsButton(
                label: tr(context, 'رفض', 'Reject'),
                kind: OpsButtonKind.danger,
                onPressed: busy ? null : () => _reject(t),
              ),
              OpsButton(
                label: tr(context, 'اعتماد وإضافة الرصيد', 'Approve & credit'),
                busy: busy,
                onPressed: busy ? null : () => _approve(t),
              ),
            ]),
          ),
        ],
      ]),
    );
  }
}

String _money(double v) {
  final fixed = v.abs().toStringAsFixed(v.abs() % 1 == 0 ? 0 : 2);
  final parts = fixed.split('.');
  final d = parts[0];
  final b = StringBuffer();
  for (var i = 0; i < d.length; i++) {
    if (i > 0 && (d.length - i) % 3 == 0) b.write(',');
    b.write(d[i]);
  }
  return '${v < 0 ? '-' : ''}$b${parts.length > 1 ? '.${parts[1]}' : ''}';
}
