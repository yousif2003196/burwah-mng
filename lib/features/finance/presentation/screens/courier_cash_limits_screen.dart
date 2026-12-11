import 'dart:async';

import 'package:flutter/material.dart';

import 'package:barwah_app/core/theme/app_colors.dart';
import 'package:barwah_app/core/widgets/brand_refresh_indicator.dart';
import 'package:barwah_app/core/widgets/ops_ui.dart';
import 'package:barwah_app/features/finance/data/datasources/courier_cash_limits_api.dart';

/// المدير المالي: حدود العهدة (أقصى كاش يفضل مع المندوب). الحد العام لكل المناديب،
/// وحد مختلف لمحافظة لو محتاج، وحد خاص لمندوب. مشرف المناديب بيشوفها بس، والمندوب بيشوف حده.
/// كل تغيير بيوصل للمناديب اللي اتأثروا كإشعار.
class CourierCashLimitsScreen extends StatefulWidget {
  const CourierCashLimitsScreen({super.key});

  @override
  State<CourierCashLimitsScreen> createState() => _CourierCashLimitsScreenState();
}

class _CourierCashLimitsScreenState extends State<CourierCashLimitsScreen> {
  final _api = CourierCashLimitsApi();
  CourierCashLimitsData? _data;
  String? _error;
  bool _loading = true;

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
    try {
      final data = await _api.load();
      if (!mounted) return;
      setState(() {
        _data = data;
        _loading = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _error = e is StateError ? e.message : '$e';
        _loading = false;
      });
    }
  }

  Future<bool> _run(Future<String> Function() call) => runAction(context, () async {
        try {
          return (ok: true, message: await call());
        } catch (e) {
          return (ok: false, message: e is StateError ? e.message : '$e');
        }
      });

  Future<void> _editPolicy(CashPolicy policy, {String? title}) async {
    final saved = await showOpsSheet<bool>(
      context,
      (_) => _PolicySheet(
        title: title ?? policy.name,
        policy: policy,
        canRemove: policy.governorateId != 0,
        onSave: (limit, alert, stop) =>
            _run(() => _api.savePolicy(policy.governorateId, limit: limit, alertPercent: alert, stopAtLimit: stop)),
        onRemove: () => _run(() => _api.removePolicy(policy.governorateId)),
      ),
    );
    if (saved == true) _load();
  }

  Future<void> _addGovernorate(CourierCashLimitsData d) async {
    final taken = {for (final g in d.governorates) g.governorateId};
    final picked = await showOpsSheet<({int id, String name, String nameEn})>(
      context,
      (sheet) => OpsSheetBody(
        title: tr(context, 'اختار المحافظة', 'Choose a governorate'),
        icon: Icons.map_outlined,
        children: [
          for (final g in d.allGovernorates.where((g) => !taken.contains(g.id)))
            ListTile(
              contentPadding: EdgeInsets.zero,
              title: Text(isArabic(context) ? g.name : g.nameEn),
              onTap: () => Navigator.of(sheet).pop(g),
            ),
        ],
      ),
    );
    if (picked == null || !mounted) return;
    await _editPolicy(
      CashPolicy({
        'governorateId': picked.id,
        'name': picked.name,
        'generalLimit': d.general.generalLimit,
        'alertPercent': d.general.alertPercent,
        'stopCashAtLimit': d.general.stopCashAtLimit,
      }),
      title: isArabic(context) ? picked.name : picked.nameEn,
    );
  }

  Future<void> _editCourier(CourierCashLimit c) async {
    final saved = await showOpsSheet<bool>(
      context,
      (_) => _CourierLimitSheet(
        courier: c,
        onSave: (limit) => _run(() => _api.setCourierLimit(c.courierId, limit)),
      ),
    );
    if (saved == true) _load();
  }

  Future<void> _addCourier() async {
    final picked = await showOpsSheet<CourierCashLimit>(context, (_) => _CourierSearchSheet(api: _api));
    if (picked != null && mounted) await _editCourier(picked);
  }

  @override
  Widget build(BuildContext context) {
    return OpsPage(
      title: tr(context, 'حدود العهدة', 'Cash limits'),
      subtitle: tr(context, 'أقصى مبلغ كاش يفضل مع المندوب', 'Max cash a courier may hold'),
      body: BrandRefreshIndicator(
        onRefresh: _load,
        child: ListView(
          physics: const AlwaysScrollableScrollPhysics(),
          padding: const EdgeInsets.fromLTRB(14, 10, 14, kOpsBottomGap),
          children: _children(),
        ),
      ),
    );
  }

  List<Widget> _children() {
    final d = _data;
    if (d == null) {
      if (_loading) {
        return const [Padding(padding: EdgeInsets.symmetric(vertical: 60), child: Center(child: CircularProgressIndicator()))];
      }
      return [OpsErrorView(message: _error ?? tr(context, 'حصل خطأ', 'Something went wrong'), onRetry: _load)];
    }
    return [
      if (_loading) const LinearProgressIndicator(minHeight: 2),
      OpsCard(
        onTap: () => _editPolicy(d.general, title: tr(context, 'الحد العام لكل المناديب', 'General limit for all couriers')),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          OpsSectionTitle(
            tr(context, 'الحد العام لكل المناديب', 'General limit for all couriers'),
            trailing: Icon(Icons.edit_outlined, size: 18, color: AppColors.textMuted),
          ),
          Text(money(d.general.generalLimit), style: TextStyle(fontSize: 26, fontWeight: FontWeight.w800, color: AppColors.ink)),
          const SizedBox(height: 6),
          Text(_policyLine(d.general), style: TextStyle(fontSize: 12, color: AppColors.textSecondary)),
        ]),
      ),
      OpsSectionTitle(
        tr(context, 'حد مختلف لمحافظة', 'Per-governorate limits'),
        trailing: Text(tr(context, 'بيغطّي على الحد العام', 'Overrides the general limit'),
            style: TextStyle(fontSize: 12, color: AppColors.textMuted)),
      ),
      if (d.governorates.isNotEmpty)
        OpsCard(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
          child: Column(children: [
            for (final g in d.governorates)
              ListTile(
                contentPadding: EdgeInsets.zero,
                title: Text(g.name, style: const TextStyle(fontWeight: FontWeight.w700)),
                subtitle: Text(_policyLine(g)),
                trailing: Text(money(g.generalLimit), style: const TextStyle(fontWeight: FontWeight.w800)),
                onTap: () => _editPolicy(g),
              ),
          ]),
        ),
      OpsButton(
        label: tr(context, '+ حد لمحافظة', '+ Limit for a governorate'),
        kind: OpsButtonKind.outline,
        onPressed: () => _addGovernorate(d),
      ),
      const SizedBox(height: 12),
      OpsSectionTitle(
        tr(context, 'حدود خاصة لمناديب', 'Custom courier limits'),
        trailing: Text(tr(context, 'بتغطّي على أي حد تاني', 'Override any other limit'),
            style: TextStyle(fontSize: 12, color: AppColors.textMuted)),
      ),
      if (d.overrides.isNotEmpty)
        OpsCard(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
          child: Column(children: [
            for (final c in d.overrides)
              ListTile(
                contentPadding: EdgeInsets.zero,
                leading: OpsAvatar(name: c.name, image: c.image, size: 40),
                title: Text(c.name, style: const TextStyle(fontWeight: FontWeight.w700)),
                subtitle: Text([c.governorate, tr(context, 'معاه ${money(c.cashInHand)}', 'Holding ${money(c.cashInHand)}')]
                    .where((s) => s.isNotEmpty)
                    .join(' · ')),
                trailing: Text(money(c.limit ?? 0), style: const TextStyle(fontWeight: FontWeight.w800)),
                onTap: () => _editCourier(c),
              ),
          ]),
        ),
      OpsButton(label: tr(context, '+ حد خاص لمندوب', '+ Custom limit for a courier'), kind: OpsButtonKind.outline, onPressed: _addCourier),
      const SizedBox(height: 12),
      OpsNote(tr(context, 'مشرفين المناديب بيشوفوا الحدود دي بس، والمندوب بيشوف حده في التطبيق. أي تغيير بيوصل للمناديب كإشعار.',
          'Couriers supervisors only see these limits; each courier sees his own. Every change notifies the couriers.')),
    ];
  }

  String _policyLine(CashPolicy p) => [
        tr(context, 'تنبيه عند ${p.alertPercent}%', 'Alert at ${p.alertPercent}%'),
        p.stopCashAtLimit
            ? tr(context, 'يقف الكاش عند الحد', 'Cash stops at the limit')
            : tr(context, 'تنبيه بس', 'Alert only'),
      ].join(' · ');
}

class _PolicySheet extends StatefulWidget {
  const _PolicySheet({required this.title, required this.policy, required this.canRemove, required this.onSave, required this.onRemove});

  final String title;
  final CashPolicy policy;
  final bool canRemove;
  final Future<bool> Function(double limit, int alertPercent, bool stopAtLimit) onSave;
  final Future<bool> Function() onRemove;

  @override
  State<_PolicySheet> createState() => _PolicySheetState();
}

class _PolicySheetState extends State<_PolicySheet> {
  late final _limit = TextEditingController(text: widget.policy.generalLimit.toStringAsFixed(0));
  late int _alert = widget.policy.alertPercent;
  late bool _stop = widget.policy.stopCashAtLimit;
  bool _busy = false;

  @override
  void dispose() {
    _limit.dispose();
    super.dispose();
  }

  Future<void> _do(Future<bool> Function() call) async {
    setState(() => _busy = true);
    final ok = await call();
    if (!mounted) return;
    setState(() => _busy = false);
    if (ok) Navigator.of(context).pop(true);
  }

  @override
  Widget build(BuildContext context) {
    final limit = double.tryParse(_limit.text.trim()) ?? 0;
    const percents = [50, 60, 70, 80, 90, 100];
    return OpsSheetBody(
      title: widget.title,
      icon: Icons.speed_outlined,
      children: [
        OpsField(
          label: tr(context, 'الحد', 'Limit'),
          controller: _limit,
          keyboardType: const TextInputType.numberWithOptions(decimal: true),
          suffix: tr(context, 'ج', 'EGP'),
          required: true,
          onChanged: (_) => setState(() {}),
        ),
        Row(children: [
          Expanded(child: Text(tr(context, 'تنبيه للمندوب لما يوصل لـ', 'Alert the courier at'))),
          DropdownButton<int>(
            value: percents.contains(_alert) ? _alert : 80,
            underline: const SizedBox.shrink(),
            items: [for (final p in percents) DropdownMenuItem(value: p, child: Text('$p%'))],
            onChanged: (v) => setState(() => _alert = v ?? 80),
          ),
        ]),
        SwitchListTile(
          value: _stop,
          onChanged: (v) => setState(() => _stop = v),
          contentPadding: EdgeInsets.zero,
          title: Text(tr(context, 'لما يوصل للحد، يقف استلام طلبات الكاش لحد ما يسلّم العهدة',
              'At the limit, stop cash orders until the cash is handed over')),
        ),
      ],
      actions: [
        OpsButton(
          label: tr(context, 'حفظ', 'Save'),
          busy: _busy,
          onPressed: limit > 0 && !_busy ? () => _do(() => widget.onSave(limit, _alert, _stop)) : null,
        ),
        if (widget.canRemove)
          OpsButton(
            label: tr(context, 'يرجع للعام', 'Use general'),
            kind: OpsButtonKind.outline,
            onPressed: _busy ? null : () => _do(widget.onRemove),
          ),
      ],
    );
  }
}

class _CourierLimitSheet extends StatefulWidget {
  const _CourierLimitSheet({required this.courier, required this.onSave});

  final CourierCashLimit courier;
  final Future<bool> Function(double? limit) onSave;

  @override
  State<_CourierLimitSheet> createState() => _CourierLimitSheetState();
}

class _CourierLimitSheetState extends State<_CourierLimitSheet> {
  late final _limit = TextEditingController(text: widget.courier.limit?.toStringAsFixed(0) ?? '');
  bool _busy = false;

  @override
  void dispose() {
    _limit.dispose();
    super.dispose();
  }

  Future<void> _save(double? limit) async {
    setState(() => _busy = true);
    final ok = await widget.onSave(limit);
    if (!mounted) return;
    setState(() => _busy = false);
    if (ok) Navigator.of(context).pop(true);
  }

  @override
  Widget build(BuildContext context) {
    final c = widget.courier;
    final limit = double.tryParse(_limit.text.trim()) ?? 0;
    return OpsSheetBody(
      title: tr(context, 'حد خاص لـ ${c.name}', 'Custom limit for ${c.name}'),
      subtitle: [c.governorate, c.phone].where((s) => s.isNotEmpty).join(' · '),
      icon: Icons.speed_outlined,
      children: [
        OpsField(
          label: tr(context, 'الحد', 'Limit'),
          controller: _limit,
          keyboardType: const TextInputType.numberWithOptions(decimal: true),
          suffix: tr(context, 'ج', 'EGP'),
          required: true,
          onChanged: (_) => setState(() {}),
        ),
      ],
      actions: [
        OpsButton(
          label: tr(context, 'حفظ', 'Save'),
          busy: _busy,
          onPressed: limit > 0 && !_busy ? () => _save(limit) : null,
        ),
        if (c.limit != null)
          OpsButton(
            label: tr(context, 'يرجع للحد العام', 'Use general limit'),
            kind: OpsButtonKind.outline,
            onPressed: _busy ? null : () => _save(null),
          ),
      ],
    );
  }
}

class _CourierSearchSheet extends StatefulWidget {
  const _CourierSearchSheet({required this.api});
  final CourierCashLimitsApi api;

  @override
  State<_CourierSearchSheet> createState() => _CourierSearchSheetState();
}

class _CourierSearchSheetState extends State<_CourierSearchSheet> {
  final _query = TextEditingController();
  Timer? _debounce;
  List<CourierCashLimit> _results = const [];
  bool _searching = false;
  String? _error;
  int _request = 0;

  @override
  void dispose() {
    _debounce?.cancel();
    _query.dispose();
    super.dispose();
  }

  void _changed(String text) {
    _debounce?.cancel();
    _debounce = Timer(const Duration(milliseconds: 400), () => _search(text.trim()));
  }

  Future<void> _search(String text) async {
    if (text.length < 2) {
      setState(() => _results = const []);
      return;
    }
    final id = ++_request;
    setState(() {
      _searching = true;
      _error = null;
    });
    try {
      final rows = await widget.api.searchCouriers(text);
      if (!mounted || id != _request) return;
      setState(() {
        _results = rows;
        _searching = false;
      });
    } catch (e) {
      if (!mounted || id != _request) return;
      setState(() {
        _error = e is StateError ? e.message : '$e';
        _searching = false;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    return OpsSheetBody(
      title: tr(context, 'اختار المندوب', 'Choose a courier'),
      icon: Icons.person_search_outlined,
      children: [
        OpsField(
          label: tr(context, 'الاسم أو الموبايل', 'Name or phone'),
          controller: _query,
          onChanged: _changed,
        ),
        if (_searching) const LinearProgressIndicator(minHeight: 2),
        if (_error != null) OpsNote(_error!, tone: OpsTone.danger),
        for (final c in _results)
          ListTile(
            contentPadding: EdgeInsets.zero,
            leading: OpsAvatar(name: c.name, image: c.image, size: 38),
            title: Text(c.name),
            subtitle: Text([c.governorate, c.phone].where((s) => s.isNotEmpty).join(' · ')),
            trailing: c.limit == null ? null : Text(money(c.limit!), style: const TextStyle(fontWeight: FontWeight.w800)),
            onTap: () => Navigator.of(context).pop(c),
          ),
      ],
    );
  }
}
