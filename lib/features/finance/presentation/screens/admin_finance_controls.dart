import 'package:flutter/material.dart';

import 'package:barwah_app/core/network/json_read.dart';
import 'package:barwah_app/core/network/ops_api.dart';
import 'package:barwah_app/core/theme/app_colors.dart';
import 'package:barwah_app/core/widgets/ops_ui.dart';
import 'package:barwah_app/features/finance/data/datasources/finance_controls_api.dart';
import 'package:barwah_app/features/finance/data/datasources/finance_gate_refs.dart';
import 'package:barwah_app/features/finance/presentation/screens/finance_accounts_screen.dart';
import 'package:barwah_app/features/finance/presentation/screens/platform_wallet_screen.dart' show platformMoney;
import 'package:barwah_app/features/finance/presentation/widgets/finance_controls_sheets.dart';
import 'package:barwah_app/features/finance/presentation/widgets/finance_gate_badge.dart';

String _when(DateTime? at) {
  if (at == null) return '';
  final l = at.toLocal();
  return '${l.year}/${l.month}/${l.day} ${l.hour.toString().padLeft(2, '0')}:${l.minute.toString().padLeft(2, '0')}';
}

String _num(double v) => v == v.roundToDouble() ? v.toStringAsFixed(0) : v.toStringAsFixed(2);

// ═══════════════════════════ الإعدادات المالية (الأدمن) ═══════════════════════════

/// حدود الشحن والسحب، رسوم الكاش، حد الموافقة التانية، إيقاف السحوبات، وطرق التحويل
/// (الأرقام اللي بتظهر لليوزر وقت الشحن، وهل الطريقة متاحة للشحن أو للسحب).
class AdminFinanceSettingsScreen extends StatefulWidget {
  const AdminFinanceSettingsScreen({super.key});

  @override
  State<AdminFinanceSettingsScreen> createState() => _AdminFinanceSettingsScreenState();
}

class _AdminFinanceSettingsScreenState extends State<AdminFinanceSettingsScreen> {
  static const _fields = [
    ('minTopUp', 'أقل شحن', 'Min top-up', 'ج.م'),
    ('maxTopUp', 'أكبر شحن', 'Max top-up', 'ج.م'),
    ('minWithdraw', 'أقل سحب', 'Min withdrawal', 'ج.م'),
    ('minWithdrawCourier', 'أقل سحب للمندوب', 'Min courier withdrawal', 'ج.م'),
    ('maxWithdraw', 'أكبر سحب في الطلب', 'Max per request', 'ج.م'),
    ('maxWithdrawPerDay', 'أقصى سحب في اليوم (0 = من غير حد)', 'Max per day (0 = none)', 'ج.م'),
    ('cashFeePercent', 'رسوم السحب الكاش', 'Cash fee', '%'),
    ('secondApprovalAbove', 'أي سحب فوق المبلغ ده محتاج موافقتك (0 = من غير)', 'Second approval above (0 = off)', 'ج.م'),
  ];

  final _api = FinanceControlsApi();
  final _ctrl = <String, TextEditingController>{for (final f in _fields) f.$1: TextEditingController()};
  List<Map<String, dynamic>> _methods = [];
  bool _paused = false;
  bool _loading = true;
  bool _saving = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    for (final c in _ctrl.values) {
      c.dispose();
    }
    super.dispose();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    final r = await OpsApi.guard(() => _api.settings(fresh: true));
    await FinanceGateRefs.refresh();
    if (!mounted) return;
    r.fold(
      (f) => setState(() {
        _error = f.message;
        _loading = false;
      }),
      (d) => setState(() {
        _fill(d);
        _loading = false;
      }),
    );
  }

  void _fill(Map<String, dynamic> d) {
    for (final f in _fields) {
      _ctrl[f.$1]!.text = _num(d.dbl(f.$1));
    }
    _paused = d.flag('withdrawalsPaused');
    _methods = [for (final m in d.objs('methods')) Map<String, dynamic>.from(m)];
  }

  Future<void> _save() async {
    final body = <String, Object?>{};
    for (final f in _fields) {
      final v = parseMoney(_ctrl[f.$1]!.text);
      if (v == null) {
        ScaffoldMessenger.maybeOf(context)?.showSnackBar(SnackBar(content: Text(tr(context, 'اكتب رقم صحيح في «${f.$2}»', 'Invalid ${f.$3}'))));
        return;
      }
      body[f.$1] = v;
    }
    body['withdrawalsPaused'] = _paused;
    body['methods'] = _methods;
    setState(() => _saving = true);
    final done = await runFinanceCall(context, () => _api.saveSettings(body));
    if (!mounted) return;
    setState(() => _saving = false);
    if (done == null) return;
    // اتبعت للموافقة: الإعدادات ما اتغيرتش، فنرجّع اللي على السيرفر والبانر بيوضح إن فيه تعديل مستني.
    if (isPendingApproval(done)) {
      await _load();
      return;
    }
    final data = done.data;
    if (data is Map) setState(() => _fill(Map<String, dynamic>.from(data)));
  }

  Future<void> _editMethod([int? index]) async {
    final result = await showOpsSheet<Map<String, dynamic>>(
      context,
      (_) => _MethodSheet(method: index == null ? null : _methods[index], takenKeys: {
        for (var i = 0; i < _methods.length; i++)
          if (i != index) _methods[i].str('key'),
      }),
    );
    if (result == null || !mounted) return;
    setState(() {
      if (index == null) {
        _methods.add(result);
      } else {
        _methods[index] = result;
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    return OpsPage(
      title: tr(context, 'الإعدادات المالية', 'Finance settings'),
      subtitle: tr(context, 'التغييرات بتتسجل وبتوصل للمشرف المالي', 'Changes are logged and sent to finance'),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : _error != null
              ? OpsErrorView(message: _error!, onRetry: _load)
              : ListView(
                  padding: const EdgeInsets.fromLTRB(14, 12, 14, 40),
                  children: [
                    FinanceGatePendingBanner(paths: const ['api/FinanceControls/settings'], onChanged: _load),
                    OpsCard(
                      borderColor: _paused ? AppColors.dangerBorder : null,
                      child: SwitchListTile(
                        contentPadding: EdgeInsets.zero,
                        value: _paused,
                        onChanged: (v) => setState(() => _paused = v),
                        title: Text(tr(context, 'وقّف تنفيذ السحوبات مؤقتًا', 'Pause withdrawals'),
                            style: TextStyle(fontWeight: FontWeight.w800, color: _paused ? AppColors.dangerDark : AppColors.ink)),
                        subtitle: Text(
                          tr(context, 'الناس تقدر تطلب، بس المالية مش هتقدر تنفّذ لحد ما ترجّعه.', 'Requests still come in but cannot be executed.'),
                          style: TextStyle(fontSize: 12, color: AppColors.textSecondary),
                        ),
                      ),
                    ),
                    OpsSectionTitle(tr(context, 'الحدود والرسوم', 'Limits & fees')),
                    for (final f in _fields) ...[
                      OpsField(
                        controller: _ctrl[f.$1],
                        label: '${tr(context, f.$2, f.$3)} (${f.$4})',
                        keyboardType: const TextInputType.numberWithOptions(decimal: true),
                      ),
                      const SizedBox(height: 10),
                    ],
                    OpsSectionTitle(
                      tr(context, 'طرق التحويل', 'Transfer methods'),
                      trailing: TextButton.icon(
                        onPressed: () => _editMethod(),
                        icon: const Icon(Icons.add, size: 18),
                        label: Text(tr(context, 'إضافة', 'Add')),
                      ),
                    ),
                    for (var i = 0; i < _methods.length; i++) _methodCard(i),
                    const SizedBox(height: 14),
                    OpsButton(label: tr(context, 'حفظ الإعدادات', 'Save settings'), busy: _saving, onPressed: _saving ? null : _save),
                  ],
                ),
    );
  }

  Widget _methodCard(int i) {
    final m = _methods[i];
    final active = m.flag('active');
    return OpsCard(
      onTap: () => _editMethod(i),
      padding: const EdgeInsets.all(12),
      margin: const EdgeInsets.only(bottom: 8),
      child: Row(children: [
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(m.str('name'), style: TextStyle(fontWeight: FontWeight.w800, color: active ? AppColors.ink : AppColors.textMuted)),
            Text(
              [m.str('number'), m.str('holder')].where((x) => x.isNotEmpty).join(' · ').ifEmpty(tr(context, 'من غير رقم', 'No number')),
              style: TextStyle(fontSize: 12, color: AppColors.textSecondary),
            ),
            const SizedBox(height: 6),
            Wrap(spacing: 6, runSpacing: 4, children: [
              if (!active) OpsBadge(tr(context, 'موقوفة', 'Off'), tone: OpsTone.neutral),
              if (active && m.flag('topUp')) OpsBadge(tr(context, 'شحن', 'Top-up'), tone: OpsTone.success),
              if (active && m.flag('withdraw')) OpsBadge(tr(context, 'سحب', 'Withdraw'), tone: OpsTone.info),
            ]),
          ]),
        ),
        Icon(Icons.edit_outlined, color: AppColors.textMuted, size: 20),
      ]),
    );
  }
}

extension on String {
  String ifEmpty(String other) => isEmpty ? other : this;
}

class _MethodSheet extends StatefulWidget {
  const _MethodSheet({this.method, required this.takenKeys});

  final Map<String, dynamic>? method;
  final Set<String> takenKeys;

  @override
  State<_MethodSheet> createState() => _MethodSheetState();
}

class _MethodSheetState extends State<_MethodSheet> {
  static const _presets = [
    ('instapay', 'إنستاباي'),
    ('vodafone_cash', 'فودافون كاش'),
    ('bank', 'تحويل بنكي'),
    ('cash', 'كاش من المكتب'),
    ('etisalat_cash', 'اتصالات كاش'),
    ('orange_cash', 'أورنج كاش'),
  ];

  late final _key = TextEditingController(text: widget.method?.str('key') ?? '');
  late final _name = TextEditingController(text: widget.method?.str('name') ?? '');
  late final _number = TextEditingController(text: widget.method?.str('number') ?? '');
  late final _holder = TextEditingController(text: widget.method?.str('holder') ?? '');
  late bool _active = widget.method?.flag('active') ?? true;
  late bool _topUp = widget.method?.flag('topUp') ?? true;
  late bool _withdraw = widget.method?.flag('withdraw') ?? true;

  bool get _isNew => widget.method == null;

  @override
  void dispose() {
    _key.dispose();
    _name.dispose();
    _number.dispose();
    _holder.dispose();
    super.dispose();
  }

  String? get _keyError {
    final k = _key.text.trim().toLowerCase();
    if (k.isEmpty) return null;
    if (!RegExp(r'^[a-z0-9_]{1,30}$').hasMatch(k)) return tr(context, 'حروف إنجليزي صغيرة وأرقام بس', 'Lowercase letters and digits only');
    if (widget.takenKeys.contains(k)) return tr(context, 'الطريقة دي موجودة', 'Already exists');
    return null;
  }

  @override
  Widget build(BuildContext context) {
    final ok = _key.text.trim().isNotEmpty && _keyError == null && _name.text.trim().length >= 2;
    return OpsSheetBody(
      title: _isNew ? tr(context, 'طريقة تحويل جديدة', 'New method') : _name.text,
      subtitle: tr(context, 'الرقم واسم صاحبه بيظهروا لليوزر وقت الشحن', 'Number and holder are shown to users when topping up'),
      icon: Icons.account_balance_outlined,
      children: [
        if (_isNew) ...[
          OpsLabel(tr(context, 'النوع', 'Type')),
          OpsChoiceWrap(
            options: [for (final p in _presets) if (!widget.takenKeys.contains(p.$1)) p.$2],
            isSelected: (x) => _presets.any((p) => p.$2 == x && p.$1 == _key.text),
            onTap: (x) {
              final p = _presets.firstWhere((p) => p.$2 == x);
              setState(() {
                _key.text = p.$1;
                if (_name.text.trim().isEmpty) _name.text = p.$2;
              });
            },
          ),
          OpsField(
            controller: _key,
            label: tr(context, 'المفتاح (إنجليزي)', 'Key'),
            hint: 'instapay',
            textDirection: TextDirection.ltr,
            errorText: _keyError,
            onChanged: (_) => setState(() {}),
          ),
          const SizedBox(height: 10),
        ],
        OpsField(controller: _name, label: tr(context, 'الاسم اللي بيظهر', 'Display name'), onChanged: (_) => setState(() {})),
        const SizedBox(height: 10),
        OpsField(controller: _number, label: tr(context, 'الرقم أو الحساب', 'Number / account'), textDirection: TextDirection.ltr),
        const SizedBox(height: 10),
        OpsField(controller: _holder, label: tr(context, 'اسم صاحب الحساب', 'Account holder')),
        SwitchListTile(
          contentPadding: EdgeInsets.zero,
          value: _active,
          onChanged: (v) => setState(() => _active = v),
          title: Text(tr(context, 'شغّالة', 'Active')),
        ),
        CheckboxListTile(
          contentPadding: EdgeInsets.zero,
          value: _topUp,
          onChanged: (v) => setState(() => _topUp = v ?? false),
          title: Text(tr(context, 'متاحة للشحن', 'For top-ups')),
        ),
        CheckboxListTile(
          contentPadding: EdgeInsets.zero,
          value: _withdraw,
          onChanged: (v) => setState(() => _withdraw = v ?? false),
          title: Text(tr(context, 'متاحة للسحب', 'For withdrawals')),
        ),
      ],
      actions: [
        OpsButton(
          label: tr(context, 'تم', 'Done'),
          onPressed: ok
              ? () => Navigator.pop(context, <String, dynamic>{
                    'key': _key.text.trim().toLowerCase(),
                    'name': _name.text.trim(),
                    'number': _number.text.trim(),
                    'holder': _holder.text.trim(),
                    'active': _active,
                    'topUp': _topUp,
                    'withdraw': _withdraw,
                  })
              : null,
        ),
      ],
    );
  }
}

// ═══════════════════════════ سجل تغييرات الإعدادات ═══════════════════════════

class FinanceSettingsLogScreen extends StatefulWidget {
  const FinanceSettingsLogScreen({super.key});

  @override
  State<FinanceSettingsLogScreen> createState() => _FinanceSettingsLogScreenState();
}

class _FinanceSettingsLogScreenState extends State<FinanceSettingsLogScreen> {
  late Future<List<Map<String, dynamic>>> _future = FinanceControlsApi().settingsLog();

  @override
  Widget build(BuildContext context) => OpsPage(
        title: tr(context, 'سجل تغييرات الإعدادات', 'Settings log'),
        body: FutureBuilder<List<Map<String, dynamic>>>(
          future: _future,
          builder: (context, snap) {
            if (snap.connectionState != ConnectionState.done) return const Center(child: CircularProgressIndicator());
            if (snap.hasError) {
              return OpsErrorView(
                message: tr(context, 'تعذر التحميل', 'Could not load'),
                onRetry: () => setState(() => _future = FinanceControlsApi().settingsLog()),
              );
            }
            final rows = snap.data ?? const [];
            if (rows.isEmpty) return OpsEmpty(text: tr(context, 'مفيش تغييرات لسه', 'No changes yet'), icon: Icons.history);
            return ListView(
              padding: const EdgeInsets.fromLTRB(14, 12, 14, 32),
              children: [
                for (final r in rows)
                  OpsCard(
                    padding: const EdgeInsets.all(12),
                    margin: const EdgeInsets.only(bottom: 8),
                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Text(r.str('label'), style: TextStyle(fontWeight: FontWeight.w800, color: AppColors.ink)),
                      const SizedBox(height: 4),
                      if (r.str('key') == 'methods')
                        Text(tr(context, 'طرق التحويل اتعدلت', 'Methods changed'), style: TextStyle(fontSize: 12.5, color: AppColors.textSecondary))
                      else
                        Text('${r.str('oldValue', '—')}  ←  ${r.str('newValue')}',
                            textDirection: TextDirection.ltr, style: TextStyle(fontSize: 13, fontWeight: FontWeight.w700, color: AppColors.ink)),
                      Text([r.str('changedBy'), _when(r.date('changedAt'))].where((x) => x.isNotEmpty).join(' · '),
                          style: TextStyle(fontSize: 11.5, color: AppColors.textMuted)),
                    ]),
                  ),
              ],
            );
          },
        ),
      );
}

// ═══════════════════════════ تعليقات السحب الشغّالة ═══════════════════════════

class FinanceHoldsScreen extends StatefulWidget {
  const FinanceHoldsScreen({super.key});

  @override
  State<FinanceHoldsScreen> createState() => _FinanceHoldsScreenState();
}

class _FinanceHoldsScreenState extends State<FinanceHoldsScreen> {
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
    final r = await OpsApi.guard(() => FinanceControlsApi().holds());
    await FinanceGateRefs.refresh();
    if (!mounted) return;
    r.fold(
      (f) => setState(() {
        _error = f.message;
        _loading = false;
      }),
      (d) => setState(() {
        _items = d;
        _loading = false;
      }),
    );
  }

  Future<void> _lift(Map<String, dynamic> h) async {
    final done = await runFinanceCall(context, () => FinanceControlsApi().liftHold(h.integer('id')));
    if (done != null && mounted) _load();
  }

  @override
  Widget build(BuildContext context) => OpsPage(
        title: tr(context, 'حسابات السحب فيها متعلّق', 'Held accounts'),
        body: RefreshIndicator(
          onRefresh: _load,
          child: ListView(
            physics: const AlwaysScrollableScrollPhysics(),
            padding: const EdgeInsets.fromLTRB(14, 12, 14, 32),
            children: [
              if (_loading)
                const Padding(padding: EdgeInsets.all(40), child: Center(child: CircularProgressIndicator()))
              else if (_error != null)
                OpsErrorView(message: _error!, onRetry: _load)
              else if (_items.isEmpty)
                OpsEmpty(text: tr(context, 'مفيش حسابات متعلّقة', 'No held accounts'), icon: Icons.lock_open)
              else
                for (final h in _items)
                  OpsCard(
                    onTap: () => pushPage<void>(context, AccountStatementScreen(id: h.integer('userId'), name: h.str('userName'))),
                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Text('${h.str('userName')} #${h.integer('userId')}', style: TextStyle(fontWeight: FontWeight.w800, color: AppColors.ink)),
                      const SizedBox(height: 4),
                      Text(h.str('reason'), style: TextStyle(fontSize: 13, color: AppColors.textSecondary)),
                      Text(
                        [
                          h.date('until') == null ? tr(context, 'لحد ما يتشال', 'Until lifted') : tr(context, 'لحد ${_when(h.date('until'))}', 'Until ${_when(h.date('until'))}'),
                          h.str('createdBy'),
                          _when(h.date('createdAt')),
                        ].where((x) => x.isNotEmpty).join(' · '),
                        style: TextStyle(fontSize: 11.5, color: AppColors.textMuted),
                      ),
                      FinanceGateBadge(lookup: () => FinanceGateRefs.forItem('api/FinanceControls/holds/${h.integer('id')}'), onChanged: _load),
                      const SizedBox(height: 8),
                      FinanceGateItemActions(
                        gate: FinanceGateRefs.forItem('api/FinanceControls/holds/${h.integer('id')}'),
                        onChanged: _load,
                        child: OpsButton(label: tr(context, 'شيل التعليق', 'Lift'), kind: OpsButtonKind.outline, onPressed: () => _lift(h)),
                      ),
                    ]),
                  ),
            ],
          ),
        ),
      );
}

/// سطر ملخص: رقم وعنوان.
String moneyText(BuildContext context, double v) => '${platformMoney(v)} ${tr(context, 'ج.م', 'EGP')}';
