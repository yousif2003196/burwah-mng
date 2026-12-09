import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'package:barwah_app/core/di/injection_container.dart';
import 'package:barwah_app/core/network/json_read.dart';
import 'package:barwah_app/core/network/ops_api.dart';
import 'package:barwah_app/core/theme/app_colors.dart';
import 'package:barwah_app/core/widgets/brand_refresh_indicator.dart';
import 'package:barwah_app/core/widgets/ops_ui.dart';
import 'package:barwah_app/features/finance/presentation/screens/finance_request_details_screen.dart';

/// طلبات التسوية بتاعة المدير التنفيذي (`api/Settlements/mine`): مين يستلم كام وليه،
/// والطلب بيمشي: المشرف المالي يراجعه ← الأدمن يوافق ← المبلغ يدخل محفظة المستلم.
class HeadSettlementsScreen extends StatefulWidget {
  const HeadSettlementsScreen({super.key});

  @override
  State<HeadSettlementsScreen> createState() => _HeadSettlementsScreenState();
}

class _HeadSettlementsScreenState extends State<HeadSettlementsScreen> {
  OpsApi get _api => sl<OpsApi>();
  bool _loading = true;
  String? _error;
  List<Map<String, dynamic>> _items = const [];

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() {
      _loading = _items.isEmpty;
      _error = null;
    });
    final r = await OpsApi.guard(() async => asJsonList(await _api.get('api/Settlements/mine')));
    if (!mounted) return;
    r.fold(
      (f) => setState(() {
        _loading = false;
        _error = f.message;
      }),
      (list) => setState(() {
        _loading = false;
        _items = list;
      }),
    );
  }

  Future<void> _new() async {
    final sent = await pushPage<bool>(context, const SettlementFormScreen());
    if (sent == true && mounted) _load();
  }

  (String, OpsTone) _status(String s) => switch (s) {
        'executed' => (tr(context, 'اتنفذ واتضاف للمحفظة', 'Paid to wallet'), OpsTone.success),
        'rejected' => (tr(context, 'المالية رفضته', 'Rejected by finance'), OpsTone.danger),
        'at_admin' => (tr(context, 'المالية وافقت · مستني الأدمن', 'Finance OK · awaiting admin'), OpsTone.info),
        'admin_approved' => (tr(context, 'الأدمن وافق · بيتنفذ', 'Admin approved · running'), OpsTone.info),
        _ => (tr(context, 'عند المشرف المالي', 'With finance'), OpsTone.warning),
      };

  @override
  Widget build(BuildContext context) {
    return OpsPage(
      title: tr(context, 'طلبات التسوية', 'Settlement requests'),
      subtitle: tr(context, 'للمشرف المالي ومنه للأدمن', 'To finance, then the admin'),
      actions: [IconButton(onPressed: _new, icon: const Icon(Icons.add_circle_outline), tooltip: tr(context, 'طلب جديد', 'New'))],
      body: BrandRefreshIndicator(
        onRefresh: _load,
        child: ListView(
          physics: const AlwaysScrollableScrollPhysics(),
          padding: const EdgeInsets.fromLTRB(14, 10, 14, kOpsBottomGap),
          children: [
            OpsNote(tr(context,
                'اكتب الجهة اللي هتستلم المبلغ وسبب التسوية. المشرف المالي بيراجع الطلب كامل (حتى لو مرتبط بمنتج أو إعلان أو خدمة)، ولو تمام بيبعته للأدمن يوافق، وبعدها المبلغ بيدخل محفظة المستلم.',
                'Name who receives the money and why. Finance reviews it, the admin approves, then it is credited.')),
            OpsButton(label: tr(context, 'طلب تسوية جديد', 'New settlement'), icon: Icons.add, onPressed: _new),
            const SizedBox(height: 12),
            if (_loading)
              const Padding(padding: EdgeInsets.symmetric(vertical: 60), child: Center(child: CircularProgressIndicator()))
            else if (_error != null)
              OpsErrorView(message: _error!, onRetry: _load)
            else if (_items.isEmpty)
              OpsEmpty(text: tr(context, 'مبعتّش طلبات تسوية لسه', 'No settlements yet'), icon: Icons.account_balance_wallet_outlined)
            else
              for (final s in _items) _card(s),
          ],
        ),
      ),
    );
  }

  Widget _card(Map<String, dynamic> s) {
    final (label, tone) = _status(s.str('status'));
    return OpsCard(
      onTap: () => pushPage<void>(context, FinanceRequestDetailsScreen(id: s.integer('id'))),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          Expanded(
            child: Text('${s.str('beneficiaryName')} · ${money(s.dbl('amount'))} ${tr(context, 'ج.م', 'EGP')}',
                style: TextStyle(fontWeight: FontWeight.w800, color: AppColors.ink)),
          ),
          OpsBadge(label, tone: tone),
        ]),
        const SizedBox(height: 6),
        Text(s.str('reason'), style: TextStyle(fontSize: 12.5, color: AppColors.textSecondary)),
        if (s.str('reviewNote').isNotEmpty)
          Text(tr(context, 'رد المالية: ${s.str('reviewNote')}', 'Finance: ${s.str('reviewNote')}'),
              style: TextStyle(fontSize: 12, color: s.str('status') == 'rejected' ? AppColors.dangerDark : AppColors.textSecondary)),
        Text('${s.str('reference')} · ${dateOf(s.date('createdAt'))}', style: TextStyle(fontSize: 11, color: AppColors.textMuted)),
      ]),
    );
  }
}

/// نموذج طلب تسوية: العنصر المرتبط (اختياري) → أطرافه، أو بحث بالاسم/الموبايل → المبلغ والسبب.
class SettlementFormScreen extends StatefulWidget {
  const SettlementFormScreen({super.key, this.linkType = 'none', this.linkId});

  /// order / service / product / ad / none.
  final String linkType;
  final int? linkId;

  @override
  State<SettlementFormScreen> createState() => _SettlementFormScreenState();
}

class _SettlementFormScreenState extends State<SettlementFormScreen> {
  OpsApi get _api => sl<OpsApi>();

  static const _types = ['order', 'service', 'product', 'ad', 'none'];
  late int _type = _types.contains(widget.linkType) ? _types.indexOf(widget.linkType) : 4;
  late final _linkId = TextEditingController(text: widget.linkId?.toString() ?? '');
  final _amount = TextEditingController();
  final _reason = TextEditingController();
  final _search = TextEditingController();

  Map<String, dynamic>? _summary;
  List<Map<String, dynamic>> _parties = const [];
  List<Map<String, dynamic>> _found = const [];
  Map<String, dynamic>? _recipient;
  String? _linkError;
  bool _loadingLink = false;
  bool _sending = false;
  Timer? _debounce;

  @override
  void initState() {
    super.initState();
    if (widget.linkId != null && _types[_type] != 'none') _loadLink();
  }

  @override
  void dispose() {
    _debounce?.cancel();
    _linkId.dispose();
    _amount.dispose();
    _reason.dispose();
    _search.dispose();
    super.dispose();
  }

  String _typeLabel(String t) => switch (t) {
        'order' => tr(context, 'طلب توصيل', 'Order'),
        'service' => tr(context, 'خدمة', 'Service'),
        'product' => tr(context, 'منتج', 'Product'),
        'ad' => tr(context, 'إعلان', 'Ad'),
        _ => tr(context, 'من غير ربط', 'None'),
      };

  Future<void> _loadLink() async {
    final id = int.tryParse(_linkId.text.trim());
    if (id == null || id <= 0) return;
    setState(() {
      _loadingLink = true;
      _linkError = null;
      _summary = null;
      _parties = const [];
      _recipient = null;
    });
    final r = await OpsApi.guard(() async => asJson(await _api.get('api/Settlements/parties', query: {'linkType': _types[_type], 'linkId': id})));
    if (!mounted) return;
    r.fold(
      (f) => setState(() {
        _loadingLink = false;
        _linkError = f.message;
      }),
      (d) => setState(() {
        _loadingLink = false;
        _summary = d.objOrNull('summary');
        _parties = d.objs('parties');
      }),
    );
  }

  void _searchUsers(String q) {
    _debounce?.cancel();
    _debounce = Timer(const Duration(milliseconds: 400), () async {
      if (q.trim().length < 3) {
        if (mounted) setState(() => _found = const []);
        return;
      }
      final r = await OpsApi.guard(() async => asJsonList(await _api.get('api/Settlements/users', query: {'q': q.trim()})));
      if (!mounted) return;
      r.fold((_) {}, (list) => setState(() => _found = list));
    });
  }

  bool get _valid =>
      _recipient != null &&
      (double.tryParse(_amount.text.trim()) ?? 0) > 0 &&
      _reason.text.trim().length >= 5 &&
      (_types[_type] == 'none' || int.tryParse(_linkId.text.trim()) != null);

  Future<void> _send() async {
    setState(() => _sending = true);
    final type = _types[_type];
    final ok = await runAction(context, () async {
      final r = await OpsApi.guard(() => _api.post('api/Settlements', {
            'recipientId': _recipient!.integer('id'),
            'amount': double.parse(_amount.text.trim()),
            'reason': _reason.text.trim(),
            'linkType': type,
            if (type != 'none') 'linkId': int.parse(_linkId.text.trim()),
          }));
      return r.fold((f) => (ok: false, message: f.message), (s) => (ok: true, message: s.message));
    });
    if (!mounted) return;
    setState(() => _sending = false);
    if (ok) Navigator.pop(context, true);
  }

  Widget _personTile(Map<String, dynamic> p, {String? role}) {
    final selected = _recipient?.integer('id') == p.integer('id');
    return OpsCard(
      borderColor: selected ? AppColors.primaryDark : null,
      onTap: () => setState(() => _recipient = p),
      child: Row(children: [
        Icon(selected ? Icons.radio_button_checked : Icons.radio_button_off, color: selected ? AppColors.primaryDark : AppColors.textMuted),
        const SizedBox(width: 10),
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(p.str('name'), style: TextStyle(fontWeight: FontWeight.w700, color: AppColors.ink)),
            Text([role ?? p.str('roleText'), p.str('phone')].where((x) => x.isNotEmpty).join(' · '),
                style: TextStyle(fontSize: 12, color: AppColors.textSecondary)),
          ]),
        ),
      ]),
    );
  }

  @override
  Widget build(BuildContext context) {
    final type = _types[_type];
    final s = _summary;
    return OpsPage(
      title: tr(context, 'طلب تسوية للمشرف المالي', 'Settlement to finance'),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(14, 10, 14, kOpsBottomGap),
        children: [
          OpsLabel(tr(context, 'التسوية مرتبطة بإيه؟', 'Linked to')),
          OpsChips(chips: [
            for (var i = 0; i < _types.length; i++)
              OpsChipData(_typeLabel(_types[i]), selected: _type == i, onTap: () {
                setState(() {
                  _type = i;
                  _summary = null;
                  _parties = const [];
                  _linkError = null;
                  _recipient = null;
                });
              }),
          ]),
          if (type != 'none') ...[
            Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Expanded(
                child: OpsField(
                  label: tr(context, 'رقم ${_typeLabel(type)}', '${_typeLabel(type)} number'),
                  controller: _linkId,
                  keyboardType: TextInputType.number,
                  inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                  errorText: _linkError,
                ),
              ),
              const SizedBox(width: 8),
              Padding(
                padding: const EdgeInsets.only(top: 26),
                child: SizedBox(
                  width: 96,
                  child: OpsButton(label: tr(context, 'هات', 'Load'), busy: _loadingLink, kind: OpsButtonKind.tonal, onPressed: _loadLink),
                ),
              ),
            ]),
            if (s != null)
              OpsCard(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(s.str('title'), style: TextStyle(fontWeight: FontWeight.w800, color: AppColors.ink)),
                  Text(
                    [
                      s.str('status'),
                      if (s.dblOrNull('total') != null) '${money(s.dbl('total'))} ${tr(context, 'ج.م', 'EGP')}',
                      if (s.str('payment').isNotEmpty) s.str('payment'),
                    ].where((x) => x.isNotEmpty).join(' · '),
                    style: TextStyle(fontSize: 12, color: AppColors.textSecondary),
                  ),
                ]),
              ),
            if (_parties.isNotEmpty) ...[
              OpsSectionTitle(tr(context, 'مين يستلم المبلغ؟', 'Who receives the money?')),
              for (final p in _parties) _personTile(p),
            ],
          ],
          OpsSectionTitle(type == 'none' || _parties.isEmpty
              ? tr(context, 'دوّر على المستلم', 'Find the recipient')
              : tr(context, 'أو جهة تانية', 'Or someone else')),
          OpsSearchField(hint: tr(context, 'الاسم أو رقم الموبايل', 'Name or phone'), controller: _search, onChanged: _searchUsers),
          for (final p in _found) _personTile(p),
          if (_recipient != null) ...[
            const SizedBox(height: 6),
            OpsNote(tr(context, 'المستلم: ${_recipient!.str('name')}', 'Recipient: ${_recipient!.str('name')}'), tone: OpsTone.success),
          ],
          OpsField(
            label: tr(context, 'المبلغ (ج.م)', 'Amount (EGP)'),
            controller: _amount,
            keyboardType: const TextInputType.numberWithOptions(decimal: true),
            onChanged: (_) => setState(() {}),
            required: true,
          ),
          OpsField(
            label: tr(context, 'سبب التسوية / سبب استلام المبلغ', 'Reason'),
            controller: _reason,
            hint: tr(context, 'مثلاً: الطلب اتأخر 4 ساعات والعميل اتضرر، تعويض جزئي', 'e.g. partial compensation for a 4-hour delay'),
            maxLines: 4,
            onChanged: (_) => setState(() {}),
            required: true,
          ),
          OpsButton(
            label: tr(context, 'ابعت للمشرف المالي', 'Send to finance'),
            icon: Icons.send_rounded,
            busy: _sending,
            onPressed: _valid && !_sending ? _send : null,
          ),
        ],
      ),
    );
  }
}
