import 'package:flutter/material.dart';

import 'package:barwah_app/core/di/injection_container.dart';
import 'package:barwah_app/core/network/json_read.dart';
import 'package:barwah_app/core/network/ops_api.dart';
import 'package:barwah_app/core/theme/app_colors.dart';
import 'package:barwah_app/core/widgets/ops_ui.dart';
import 'package:barwah_app/features/finance/data/datasources/finance_controls_api.dart';
import 'package:barwah_app/features/finance/data/datasources/finance_gate_refs.dart';
import 'package:barwah_app/features/finance/presentation/screens/platform_wallet_screen.dart' show platformMoney;
import 'package:barwah_app/features/finance/presentation/widgets/finance_controls_sheets.dart';
import 'package:barwah_app/features/finance/presentation/widgets/finance_gate_badge.dart';

/// كل نسب وأسعار التطبيق (`api/FinancialSupervisor/commissions` للعرض). المشرف المالي بس اللي بيعدّل،
/// وأي تعديل بيروح للأدمن العام يوافق؛ ولو الأدمن عدّل من هنا بيروح طلب للمشرف المالي (FinanceGate على السيرفر).
/// - عمولة التجار العامة: `PUT api/FinanceRates/merchant-commission` (نسبة أو مبلغ ثابت).
/// - سعر التوصيل: `PUT api/FinanceRates/delivery-pricing`.
/// - عمولة التوصيل ورسوم الكاش: الإعدادات المالية (`PUT api/FinanceControls/settings`).
/// - نسبة التطبيق من الخدمات ونسب الأقسام: `PUT api/Admin/service-commission`.
/// - رسوم الدفع عند الاستلام ونصيب المندوب ونسب المحافظات: `PUT api/BossOfSupervisor/cod-fee`.
class AdminRatesScreen extends StatefulWidget {
  const AdminRatesScreen({super.key});

  @override
  State<AdminRatesScreen> createState() => _AdminRatesScreenState();
}

class _AdminRatesScreenState extends State<AdminRatesScreen> {
  Map<String, dynamic>? _data;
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
    final r = await OpsApi.guard(() async => asJson(await _api.get('api/FinancialSupervisor/commissions', query: {'period': 'month'})));
    await FinanceGateRefs.refresh();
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

  /// كل الـ endpoints اللي الشاشة دي بتعدّل بيها (للبانر).
  static const _gatePaths = [
    'api/FinanceRates/merchant-commission',
    'api/FinanceRates/delivery-pricing',
    'api/FinanceControls/settings',
    'api/Admin/service-commission',
    'api/BossOfSupervisor/cod-fee',
  ];

  /// طلب البوابة على النسبة دي (لو فيه).
  FinanceGateRef? _gateFor(String key) => switch (key) {
        'merchant_commission' => FinanceGateRefs.forEndpoint('api/FinanceRates/merchant-commission'),
        'delivery_price' => FinanceGateRefs.forEndpoint('api/FinanceRates/delivery-pricing'),
        'courier_commission' => FinanceGateRefs.forEndpoint('api/FinanceControls/settings', bodyKey: 'courierCommissionPercent'),
        'withdrawal_fee' => FinanceGateRefs.forEndpoint('api/FinanceControls/settings', bodyKey: 'cashFeePercent'),
        'service_commission' => FinanceGateRefs.forEndpoint('api/Admin/service-commission'),
        'cod_fee' => FinanceGateRefs.forEndpoint('api/BossOfSupervisor/cod-fee'),
        _ => null,
      };

  List<Map<String, dynamic>> get _subs => _data?.objs('serviceSubCategories') ?? const [];
  List<Map<String, dynamic>> get _govs => _data?.objs('codGovernorates') ?? const [];

  Future<void> _save(Future<OpsResult> Function() call) async {
    final done = await runFinanceCall(context, call);
    if (done != null && mounted) _load();
  }

  Future<void> _edit(Map<String, dynamic> rate) async {
    final e = rate.obj('edit');
    final key = rate.str('key');
    if (key == 'delivery_price') {
      final d = await showOpsSheet<({double base, double freeKm, double perKm})>(
        context,
        (_) => _DeliverySheet(base: e.dbl('value'), freeKm: e.dbl('freeKm'), perKm: e.dbl('perKm')),
      );
      if (d == null || !mounted) return;
      await _save(() => _api.put('api/FinanceRates/delivery-pricing',
          {'baseDeliveryFee': d.base, 'deliveryFreeDistanceKm': d.freeKm, 'deliveryPricePerExtraKm': d.perKm}));
      return;
    }
    final result = await showOpsSheet<_RateResult>(
      context,
      (_) => _RateSheet(
        title: rate.str('title'),
        allowFixed: key == 'merchant_commission',
        fixed: e.str('type') == 'fixed',
        value: e.dbl('value'),
        share: key == 'cod_fee' ? e.dbl('share') : null,
        note: switch (key) {
          'merchant_commission' => tr(context, 'على التجار اللي ملهمش عمولة خاصة، وبيوصلهم إشعار. الطلبات القديمة مش بتتأثر.',
              'Applies to merchants without a custom rate; they are notified.'),
          'cod_fee' => tr(context, 'صفر يلغي الرسوم، أو من 2% لـ 15%. على الطلبات الجديدة بس.', '0 turns it off, or 2% to 15%.'),
          'service_commission' => tr(context, 'على المقدمين اللي هيتختاروا من دلوقتي.', 'Applies to providers chosen from now on.'),
          'withdrawal_fee' => tr(context, 'على السحب والشحن بمحفظة كاش. من 0% لـ 50%.', 'On cash-wallet top-ups and withdrawals.'),
          _ => tr(context, 'على الرحلات الجديدة.', 'Applies to new trips.'),
        },
      ),
    );
    if (result == null || !mounted) return;
    switch (key) {
      case 'merchant_commission':
        await _save(() => _api.put('api/FinanceRates/merchant-commission', {'type': result.fixed ? 'fixed' : 'percent', 'value': result.value}));
      case 'courier_commission':
        await _save(() => FinanceControlsApi().saveSettings({'courierCommissionPercent': result.value}));
      case 'withdrawal_fee':
        await _save(() => FinanceControlsApi().saveSettings({'cashFeePercent': result.value}));
      case 'service_commission':
        await _save(() => _api.put('api/Admin/service-commission', {
              'percent': result.value,
              'subCategories': [for (final s in _subs) {'subCategoryId': s.integer('subCategoryId'), 'percent': s.dbl('percent')}],
            }));
      case 'cod_fee':
        await _save(() => _api.put('api/BossOfSupervisor/cod-fee', {
              'percent': result.value,
              'courierSharePercent': result.share ?? 0,
              'governorates': [for (final g in _govs) {'governorateId': g.integer('governorateId'), 'percent': g.dbl('percent')}],
            }));
    }
  }

  /// نسبة قسم خدمة أو محافظة: تعديل أو حذف (يرجع للعامة).
  Future<void> _editListItem({required bool service, required Map<String, dynamic> item}) async {
    final result = await showOpsSheet<_RateResult>(
      context,
      (_) => _RateSheet(
        title: item.str('name'),
        value: item.dbl('percent'),
        note: service
            ? tr(context, 'نسبة خاصة للقسم ده بدل العامة.', 'A rate for this category instead of the general one.')
            : tr(context, 'صفر يلغي الرسوم في المحافظة، أو من 2% لـ 15%.', '0 turns it off here, or 2% to 15%.'),
        canRemove: true,
      ),
    );
    if (result == null || !mounted) return;
    final general = _data!.objs('rates').firstWhere(
          (r) => r.str('key') == (service ? 'service_commission' : 'cod_fee'),
          orElse: () => const <String, dynamic>{},
        ).obj('edit');
    if (service) {
      final id = item.integer('subCategoryId');
      await _save(() => _api.put('api/Admin/service-commission', {
            'percent': general.dbl('value'),
            'subCategories': [
              for (final s in _subs)
                if (s.integer('subCategoryId') != id) {'subCategoryId': s.integer('subCategoryId'), 'percent': s.dbl('percent')},
              if (!result.remove) {'subCategoryId': id, 'percent': result.value},
            ],
          }));
    } else {
      final id = item.integer('governorateId');
      await _save(() => _api.put('api/BossOfSupervisor/cod-fee', {
            'percent': general.dbl('value'),
            'courierSharePercent': general.dbl('share'),
            'governorates': [
              for (final g in _govs)
                if (g.integer('governorateId') != id) {'governorateId': g.integer('governorateId'), 'percent': g.dbl('percent')},
              if (!result.remove) {'governorateId': id, 'percent': result.value},
            ],
          }));
    }
  }

  @override
  Widget build(BuildContext context) {
    final d = _data;
    return OpsPage(
      title: tr(context, 'النسب والأسعار', 'Rates & prices'),
      subtitle: tr(context, 'أي تعديل بيستنى الموافقة قبل ما يتطبق', 'Every change waits for approval'),
      body: RefreshIndicator(
        onRefresh: _load,
        child: ListView(
          physics: const AlwaysScrollableScrollPhysics(),
          padding: const EdgeInsets.fromLTRB(14, 12, 14, 32),
          children: [
            if (_loading && d == null)
              const Padding(padding: EdgeInsets.all(40), child: Center(child: CircularProgressIndicator()))
            else if (d == null)
              OpsErrorView(message: _error ?? tr(context, 'تعذر التحميل', 'Could not load'), onRetry: _load)
            else ...[
              FinanceGatePendingBanner(paths: _gatePaths, onChanged: _load),
              for (final r in d.objs('rates'))
                OpsCard(
                  onTap: r['edit'] is Map ? () => _edit(r) : null,
                  child: Row(children: [
                    Expanded(
                      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                        Text(r.str('title'), style: TextStyle(fontWeight: FontWeight.w900, color: AppColors.ink)),
                        const SizedBox(height: 2),
                        Text(r.str('value'), style: TextStyle(fontSize: 13, fontWeight: FontWeight.w800, color: AppColors.infoDark)),
                        if (r.str('note').trim().isNotEmpty)
                          Text(r.str('note'), style: TextStyle(fontSize: 12, color: AppColors.textSecondary)),
                        Text(
                          tr(context, 'دخلت الشهر ده: ${platformMoney(r.obj('revenue').dbl('amount'))} ج.م', 'This month: ${platformMoney(r.obj('revenue').dbl('amount'))}'),
                          style: TextStyle(fontSize: 11.5, color: AppColors.textMuted),
                        ),
                        if (_gateFor(r.str('key')) case final gate?)
                          Padding(padding: const EdgeInsets.only(top: 6), child: FinanceGateChip(gate: gate, onChanged: _load)),
                      ]),
                    ),
                    if (r['edit'] is Map) Icon(Icons.edit_outlined, color: AppColors.textMuted, size: 20),
                  ]),
                ),
              if (_subs.isNotEmpty) ...[
                OpsSectionTitle(tr(context, 'نسب خاصة لأقسام الخدمات', 'Per service category')),
                OpsCard(
                  padding: EdgeInsets.zero,
                  child: Column(children: [
                    for (final s in _subs) _listRow(s, () => _editListItem(service: true, item: s)),
                  ]),
                ),
              ],
              if (_govs.isNotEmpty) ...[
                OpsSectionTitle(tr(context, 'رسوم الدفع عند الاستلام حسب المحافظة', 'COD by governorate')),
                OpsCard(
                  padding: EdgeInsets.zero,
                  child: Column(children: [
                    for (final g in _govs) _listRow(g, () => _editListItem(service: false, item: g)),
                  ]),
                ),
              ],
            ],
          ],
        ),
      ),
    );
  }

  Widget _listRow(Map<String, dynamic> x, VoidCallback onTap) => InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 11),
          child: Row(children: [
            Expanded(child: Text(x.str('name'), style: TextStyle(fontSize: 13, color: AppColors.ink))),
            Text('${_pct(x.dbl('percent'))}%', style: TextStyle(fontWeight: FontWeight.w800, color: AppColors.ink)),
            const SizedBox(width: 6),
            Icon(Icons.edit_outlined, size: 16, color: AppColors.textMuted),
          ]),
        ),
      );
}

String _pct(double v) => v == v.roundToDouble() ? v.toStringAsFixed(0) : v.toStringAsFixed(2);

class _RateResult {
  const _RateResult({required this.value, this.fixed = false, this.share, this.remove = false});
  final double value;
  final bool fixed;
  final double? share;
  final bool remove;
}

class _RateSheet extends StatefulWidget {
  const _RateSheet({
    required this.title,
    required this.value,
    required this.note,
    this.allowFixed = false,
    this.fixed = false,
    this.share,
    this.canRemove = false,
  });

  final String title;
  final double value;
  final String note;
  final bool allowFixed;
  final bool fixed;
  final double? share;
  final bool canRemove;

  @override
  State<_RateSheet> createState() => _RateSheetState();
}

class _RateSheetState extends State<_RateSheet> {
  late final _value = TextEditingController(text: _pct(widget.value));
  late final _share = TextEditingController(text: widget.share == null ? '' : _pct(widget.share!));
  late bool _fixed = widget.fixed;

  @override
  void dispose() {
    _value.dispose();
    _share.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final v = parseMoney(_value.text);
    final s = widget.share == null ? 0 : parseMoney(_share.text);
    final ok = v != null && v >= 0 && (_fixed || v <= 100) && s != null && s >= 0 && s <= 100;
    return OpsSheetBody(
      title: widget.title,
      icon: Icons.percent,
      children: [
        OpsNote(widget.note),
        if (widget.allowFixed)
          OpsSegmented(
            labels: [tr(context, 'نسبة %', 'Percent'), tr(context, 'مبلغ ثابت', 'Fixed')],
            index: _fixed ? 1 : 0,
            onChanged: (i) => setState(() => _fixed = i == 1),
          ),
        OpsField(
          controller: _value,
          label: _fixed ? tr(context, 'المبلغ على كل طلب (ج.م)', 'Amount per order (EGP)') : tr(context, 'النسبة %', 'Percent'),
          keyboardType: const TextInputType.numberWithOptions(decimal: true),
          onChanged: (_) => setState(() {}),
        ),
        if (widget.share != null) ...[
          const SizedBox(height: 10),
          OpsField(
            controller: _share,
            label: tr(context, 'نصيب المندوب من الرسوم %', 'Courier share %'),
            keyboardType: const TextInputType.numberWithOptions(decimal: true),
            onChanged: (_) => setState(() {}),
          ),
        ],
      ],
      actions: [
        OpsButton(
          label: tr(context, 'ابعت للموافقة', 'Send for approval'),
          onPressed: ok ? () => Navigator.pop(context, _RateResult(value: v!, fixed: _fixed, share: widget.share == null ? null : s!.toDouble())) : null,
        ),
        if (widget.canRemove)
          OpsButton(
            label: tr(context, 'ارجع للعامة', 'Use general'),
            kind: OpsButtonKind.outline,
            onPressed: () => Navigator.pop(context, const _RateResult(value: 0, remove: true)),
          ),
      ],
    );
  }
}

class _DeliverySheet extends StatefulWidget {
  const _DeliverySheet({required this.base, required this.freeKm, required this.perKm});

  final double base;
  final double freeKm;
  final double perKm;

  @override
  State<_DeliverySheet> createState() => _DeliverySheetState();
}

class _DeliverySheetState extends State<_DeliverySheet> {
  late final _base = TextEditingController(text: _pct(widget.base));
  late final _free = TextEditingController(text: _pct(widget.freeKm));
  late final _perKm = TextEditingController(text: _pct(widget.perKm));

  @override
  void dispose() {
    _base.dispose();
    _free.dispose();
    _perKm.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final b = parseMoney(_base.text);
    final f = parseMoney(_free.text);
    final k = parseMoney(_perKm.text);
    final ok = b != null && b > 0 && b <= 1000 && f != null && f >= 0.5 && f <= 100 && k != null && k > 0 && k <= 500;
    const kb = TextInputType.numberWithOptions(decimal: true);
    return OpsSheetBody(
      title: tr(context, 'سعر التوصيل', 'Delivery price'),
      icon: Icons.delivery_dining_outlined,
      children: [
        OpsNote(tr(context, 'على الطلبات الجديدة بس، وكل الكباتن بيوصلهم إشعار بعد ما يتطبق.', 'New orders only; captains are notified.')),
        OpsField(controller: _base, label: tr(context, 'السعر الأساسي (ج.م)', 'Base price (EGP)'), keyboardType: kb, onChanged: (_) => setState(() {})),
        const SizedBox(height: 10),
        OpsField(controller: _free, label: tr(context, 'بيغطي أول كام كم', 'Covers the first km'), keyboardType: kb, onChanged: (_) => setState(() {})),
        const SizedBox(height: 10),
        OpsField(controller: _perKm, label: tr(context, 'سعر الكيلو الزيادة (ج.م)', 'Per extra km (EGP)'), keyboardType: kb, onChanged: (_) => setState(() {})),
      ],
      actions: [
        OpsButton(
          label: tr(context, 'ابعت للموافقة', 'Send for approval'),
          onPressed: ok ? () => Navigator.pop(context, (base: b!, freeKm: f!, perKm: k!)) : null,
        ),
      ],
    );
  }
}
