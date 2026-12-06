import 'package:flutter/material.dart';

import 'package:barwah_app/core/di/injection_container.dart';
import 'package:barwah_app/core/network/json_read.dart';
import 'package:barwah_app/core/network/ops_api.dart';
import 'package:barwah_app/core/theme/app_colors.dart';
import 'package:barwah_app/core/widgets/brand_refresh_indicator.dart';
import 'package:barwah_app/core/widgets/ops_ui.dart';

/// المدير التنفيذي: رسوم الدفع عند الاستلام.
/// - النسبة العامة: 0 (مفيش رسوم) أو من 2% لـ 15% من قيمة المنتجات (من غير التوصيل).
/// - نصيب المندوب من الرسوم (والباقي للتطبيق).
/// - نسبة خاصة لأي محافظة (محافظة التاجر)، والباقي بياخد العامة.
/// التغيير بيسري على الطلبات الجديدة بس.
class HeadCodFeeScreen extends StatefulWidget {
  const HeadCodFeeScreen({super.key});

  @override
  State<HeadCodFeeScreen> createState() => _HeadCodFeeScreenState();
}

class _HeadCodFeeScreenState extends State<HeadCodFeeScreen> {
  OpsApi get _api => sl<OpsApi>();

  final _percent = TextEditingController();
  final _share = TextEditingController();

  bool _loading = true;
  bool _saving = false;
  String? _error;
  Map<String, dynamic> _data = const {};

  /// النسب الخاصة: محافظة ← نسبة (0 = مفيش رسوم في المحافظة دي).
  final Map<int, double> _custom = {};
  String _q = '';

  double get _min => _data.dbl('minPercent', 2);
  double get _max => _data.dbl('maxPercent', 15);

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _percent.dispose();
    _share.dispose();
    super.dispose();
  }

  static String _num(double v) => v == v.roundToDouble() ? v.toStringAsFixed(0) : v.toStringAsFixed(2);

  Future<void> _load() async {
    setState(() {
      _loading = _data.isEmpty;
      _error = null;
    });
    final r = await OpsApi.guard(() async => asJson(await _api.get('api/BossOfSupervisor/cod-fee')));
    if (!mounted) return;
    r.fold(
      (f) => setState(() {
        _loading = false;
        _error = f.message;
      }),
      (data) => setState(() {
        _loading = false;
        _data = data;
        _percent.text = _num(data.dbl('percent'));
        _share.text = _num(data.dbl('courierSharePercent'));
        _custom
          ..clear()
          ..addEntries(data
              .objs('governorates')
              .where((g) => g.flag('custom'))
              .map((g) => MapEntry(g.integer('governorateId'), g.dbl('percent'))));
      }),
    );
  }

  bool _validPercent(double? p) => p != null && (p == 0 || (p >= _min && p <= _max));

  Future<void> _save() async {
    final percent = double.tryParse(_percent.text.trim());
    final share = double.tryParse(_share.text.trim());
    if (!_validPercent(percent)) {
      _toast(tr(context, 'النسبة لازم تكون 0 أو من ${_num(_min)}% لـ ${_num(_max)}%',
          'Percent must be 0 or between ${_num(_min)}% and ${_num(_max)}%'));
      return;
    }
    if (share == null || share < 0 || share > 100) {
      _toast(tr(context, 'نصيب المندوب لازم يكون من 0% لـ 100%', 'Courier share must be 0–100%'));
      return;
    }
    setState(() => _saving = true);
    await runAction(context, () async {
      final r = await OpsApi.guard(() => _api.put('api/BossOfSupervisor/cod-fee', {
            'percent': percent,
            'courierSharePercent': share,
            'governorates': [
              for (final e in _custom.entries) {'governorateId': e.key, 'percent': e.value},
            ],
          }));
      return r.fold((f) => (ok: false, message: f.message), (res) => (ok: true, message: res.message));
    });
    if (!mounted) return;
    setState(() => _saving = false);
    _load();
  }

  void _toast(String text) => ScaffoldMessenger.maybeOf(context)
      ?.showSnackBar(SnackBar(content: Text(text), backgroundColor: AppColors.danger));

  Future<void> _editGovernorate(Map<String, dynamic> g) async {
    final id = g.integer('governorateId');
    final controller = TextEditingController(text: _custom.containsKey(id) ? _num(_custom[id]!) : '');
    final result = await showOpsSheet<({bool clear, double? value})>(
      context,
      (ctx) => Padding(
        padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(ctx).bottom),
        child: OpsSheetBody(
          title: tr(ctx, 'نسبة ${g.str('name')}', '${g.str('name')} rate'),
          subtitle: tr(ctx, '0 = مفيش رسوم في المحافظة دي، أو من ${_num(_min)}% لـ ${_num(_max)}%',
              '0 = no fee here, or ${_num(_min)}%–${_num(_max)}%'),
          icon: Icons.percent_rounded,
          children: [
            OpsField(
              label: tr(ctx, 'النسبة', 'Percent'),
              controller: controller,
              keyboardType: const TextInputType.numberWithOptions(decimal: true),
              suffix: '%',
              hint: tr(ctx, 'العامة: ${_percent.text}%', 'General: ${_percent.text}%'),
            ),
          ],
          actions: [
            OpsButtonRow(children: [
              if (_custom.containsKey(id))
                OpsButton(
                  label: tr(ctx, 'رجّعها للعامة', 'Use general'),
                  kind: OpsButtonKind.outline,
                  onPressed: () => Navigator.pop(ctx, (clear: true, value: null)),
                ),
              OpsButton(
                label: tr(ctx, 'تمام', 'Done'),
                onPressed: () => Navigator.pop(ctx, (clear: false, value: double.tryParse(controller.text.trim()))),
              ),
            ]),
          ],
        ),
      ),
    );
    controller.dispose();
    if (result == null || !mounted) return;
    if (result.clear) {
      setState(() => _custom.remove(id));
      return;
    }
    if (!_validPercent(result.value)) {
      _toast(tr(context, 'النسبة لازم تكون 0 أو من ${_num(_min)}% لـ ${_num(_max)}%',
          'Percent must be 0 or between ${_num(_min)}% and ${_num(_max)}%'));
      return;
    }
    setState(() => _custom[id] = result.value!);
  }

  @override
  Widget build(BuildContext context) {
    final govs = _data
        .objs('governorates')
        .where((g) => _q.isEmpty || g.str('name').contains(_q))
        .toList()
      ..sort((a, b) {
        final ca = _custom.containsKey(a.integer('governorateId')) ? 0 : 1;
        final cb = _custom.containsKey(b.integer('governorateId')) ? 0 : 1;
        return ca != cb ? ca - cb : b.dbl('fees').compareTo(a.dbl('fees'));
      });
    final general = double.tryParse(_percent.text.trim()) ?? 0;
    return OpsPage(
      title: tr(context, 'رسوم الدفع عند الاستلام', 'Cash on delivery fee'),
      subtitle: tr(context, 'نسبة من قيمة المنتجات (من غير التوصيل)', 'A percent of the products (delivery excluded)'),
      body: BrandRefreshIndicator(
        onRefresh: _load,
        child: ListView(
          physics: const AlwaysScrollableScrollPhysics(),
          padding: const EdgeInsets.fromLTRB(14, 10, 14, kOpsBottomGap),
          children: [
            if (_loading)
              const Padding(padding: EdgeInsets.symmetric(vertical: 60), child: Center(child: CircularProgressIndicator()))
            else if (_error != null)
              OpsErrorView(message: _error!, onRetry: _load)
            else ...[
              OpsStatsRow(tiles: [
                OpsStatTile(
                  label: tr(context, 'رسوم آخر ${_data.integer('days')} يوم', 'Fees, last ${_data.integer('days')} days'),
                  value: money(_data.dbl('totalFees')),
                  highlighted: true,
                ),
                OpsStatTile(label: tr(context, 'للتطبيق', 'App'), value: money(_data.dbl('totalApp'))),
                OpsStatTile(label: tr(context, 'للمناديب', 'Couriers'), value: money(_data.dbl('totalCourierShare'))),
              ]),
              const SizedBox(height: 12),
              OpsCard(
                child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                  OpsField(
                    label: tr(context, 'النسبة العامة', 'General percent'),
                    controller: _percent,
                    keyboardType: const TextInputType.numberWithOptions(decimal: true),
                    suffix: '%',
                    hint: tr(context, '0 = مفيش رسوم', '0 = no fee'),
                    onChanged: (_) => setState(() {}),
                  ),
                  const SizedBox(height: 10),
                  OpsField(
                    label: tr(context, 'نصيب المندوب من الرسوم', "Courier's share of the fee"),
                    controller: _share,
                    keyboardType: const TextInputType.numberWithOptions(decimal: true),
                    suffix: '%',
                    hint: tr(context, 'والباقي للتطبيق', 'The rest goes to the app'),
                  ),
                  const SizedBox(height: 6),
                  OpsNote(
                    tr(
                      context,
                      'العميل بيدفعها كاش مع الطلب لو اختار الدفع عند الاستلام، وبتظهرله كسطر منفصل قبل التأكيد. '
                          'المحافظة = محافظة التاجر. لو الطلب اتلغى الرسوم بتتشال. التغيير على الطلبات الجديدة بس.',
                      'Paid in cash with the order when the customer picks cash on delivery, shown as its own line before '
                          'confirming. The governorate is the store\'s. Cancelled orders drop the fee. Applies to new orders only.',
                    ),
                    margin: EdgeInsets.zero,
                  ),
                ]),
              ),
              const SizedBox(height: 6),
              OpsSectionTitle(tr(context, 'نسب المحافظات', 'Governorate rates'),
                  trailing: Text(tr(context, '${_custom.length} خاصة', '${_custom.length} custom'),
                      style: TextStyle(fontSize: 12, color: AppColors.textMuted))),
              OpsSearchField(
                hint: tr(context, 'دوّر على محافظة', 'Search governorate'),
                onChanged: (v) => setState(() => _q = v.trim()),
              ),
              const SizedBox(height: 8),
              for (final g in govs) _governorate(g, general),
              const SizedBox(height: 12),
              OpsButton(
                label: tr(context, 'حفظ', 'Save'),
                icon: Icons.check_rounded,
                busy: _saving,
                onPressed: _saving ? null : _save,
              ),
            ],
          ],
        ),
      ),
    );
  }

  Widget _governorate(Map<String, dynamic> g, double general) {
    final id = g.integer('governorateId');
    final custom = _custom.containsKey(id);
    final p = custom ? _custom[id]! : general;
    return OpsCard(
      onTap: () => _editGovernorate(g),
      borderColor: custom ? AppColors.infoBorder : null,
      child: Row(children: [
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(g.str('name'), style: TextStyle(fontWeight: FontWeight.w800, fontSize: 14, color: AppColors.ink)),
            if (g.integer('orders') > 0)
              Text(
                tr(context, '${g.integer('orders')} طلب · ${money(g.dbl('fees'))}', '${g.integer('orders')} orders · ${money(g.dbl('fees'))}'),
                style: TextStyle(fontSize: 11.5, color: AppColors.textMuted),
              ),
          ]),
        ),
        OpsBadge(
          p <= 0 ? tr(context, 'مفيش رسوم', 'No fee') : '${_num(p)}%',
          tone: custom ? OpsTone.info : OpsTone.neutral,
        ),
        const SizedBox(width: 6),
        Text(custom ? tr(context, 'خاصة', 'Custom') : tr(context, 'العامة', 'General'),
            style: TextStyle(fontSize: 11, color: AppColors.textMuted)),
      ]),
    );
  }
}
