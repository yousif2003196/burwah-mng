import 'package:flutter/material.dart';

import 'package:barwah_app/core/di/injection_container.dart';
import 'package:barwah_app/core/network/json_read.dart';
import 'package:barwah_app/core/network/ops_api.dart';
import 'package:barwah_app/core/widgets/ops_ui.dart';
import 'package:barwah_app/features/finance/presentation/widgets/finance_controls_sheets.dart';

/// أسعار ومدد باقات الإعلانات (العادية / مميز / VIP): الأدمن العام بس، من غير موافقة المالية؛
/// المشرف المالي بيوصله إشعار بالتعديل (`api/FinanceControls/promotion-prices`).
/// سعر الباقة العادية أكبر من 0 يعني إن الإعلان الجديد ما يتنشرش غير بعد ما يتدفع.
/// المدد الجديدة بتتطبق على الإعلانات وطلبات الترويج الجديدة بس؛ القديمة بتكمل بمدتها.
Future<void> showPromotionPricesSheet(BuildContext context) async {
  final api = sl<OpsApi>();
  final current = await OpsApi.guard(() async => asJson(await api.get('api/FinanceControls/promotion-prices')));
  if (!context.mounted) return;
  final data = current.fold((f) {
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(f.message)));
    return null;
  }, (d) => d);
  if (data == null) return;
  final result = await showOpsSheet<_Plans>(
    context,
    (_) => _PricesSheet(
      initial: _Plans(
        free: data.dbl('free'),
        featured: data.dbl('featured'),
        vip: data.dbl('vip'),
        freeDays: data.integer('freeDays', 15),
        featuredDays: data.integer('featuredDays', 2),
        featuredAfterDays: data.integer('featuredAfterDays', 13),
        vipDays: data.integer('vipDays', 5),
        vipAfterDays: data.integer('vipAfterDays', 10),
      ),
    ),
  );
  if (result == null || !context.mounted) return;
  await runFinanceCall(
    context,
    () => api.put('api/FinanceControls/promotion-prices', {
      'free': result.free,
      'featured': result.featured,
      'vip': result.vip,
      'freeDays': result.freeDays,
      'featuredDays': result.featuredDays,
      'featuredAfterDays': result.featuredAfterDays,
      'vipDays': result.vipDays,
      'vipAfterDays': result.vipAfterDays,
    }),
  );
}

class _Plans {
  const _Plans({
    required this.free,
    required this.featured,
    required this.vip,
    required this.freeDays,
    required this.featuredDays,
    required this.featuredAfterDays,
    required this.vipDays,
    required this.vipAfterDays,
  });

  final double free;
  final double featured;
  final double vip;
  final int freeDays;
  final int featuredDays;
  final int featuredAfterDays;
  final int vipDays;
  final int vipAfterDays;
}

const _maxDays = 365;

String _n(double v) => v == v.roundToDouble() ? v.toStringAsFixed(0) : v.toStringAsFixed(2);

bool _valid(double? v) => v != null && v >= 0 && v <= 100000;

int? _days(String text) => int.tryParse(text.trim());

bool _validDays(int? d, {int min = 1}) => d != null && d >= min && d <= _maxDays;

class _PricesSheet extends StatefulWidget {
  const _PricesSheet({required this.initial});

  final _Plans initial;

  @override
  State<_PricesSheet> createState() => _PricesSheetState();
}

class _PricesSheetState extends State<_PricesSheet> {
  late final _free = TextEditingController(text: _n(widget.initial.free));
  late final _featured = TextEditingController(text: _n(widget.initial.featured));
  late final _vip = TextEditingController(text: _n(widget.initial.vip));
  late final _freeDays = TextEditingController(text: '${widget.initial.freeDays}');
  late final _featuredDays = TextEditingController(text: '${widget.initial.featuredDays}');
  late final _featuredAfter = TextEditingController(text: '${widget.initial.featuredAfterDays}');
  late final _vipDays = TextEditingController(text: '${widget.initial.vipDays}');
  late final _vipAfter = TextEditingController(text: '${widget.initial.vipAfterDays}');

  @override
  void dispose() {
    for (final c in [_free, _featured, _vip, _freeDays, _featuredDays, _featuredAfter, _vipDays, _vipAfter]) {
      c.dispose();
    }
    super.dispose();
  }

  Widget _gap([double h = 10]) => SizedBox(height: h);

  Widget _field(TextEditingController c, String label, {bool decimal = false}) => OpsField(
        controller: c,
        label: label,
        keyboardType: decimal ? const TextInputType.numberWithOptions(decimal: true) : TextInputType.number,
        onChanged: (_) => setState(() {}),
      );

  /// سطر بيوضح مدة الإعلان كلها على الباقة.
  Widget _total(int? days, int? after) {
    if (days == null || after == null) return const SizedBox.shrink();
    return Padding(
      padding: const EdgeInsets.only(top: 6),
      child: OpsNote(tr(context, 'مدة الإعلان كلها: ${days + after} يوم ($days باقة + $after عادي، وبعدها يخلص)',
          'Whole ad life: ${days + after} days ($days plan + $after standard, then it ends)')),
    );
  }

  @override
  Widget build(BuildContext context) {
    final fr = parseMoney(_free.text);
    final f = parseMoney(_featured.text);
    final v = parseMoney(_vip.text);
    final frD = _days(_freeDays.text);
    final fD = _days(_featuredDays.text);
    final fA = _days(_featuredAfter.text);
    final vD = _days(_vipDays.text);
    final vA = _days(_vipAfter.text);
    final daysOk = _validDays(frD) &&
        _validDays(fD) &&
        _validDays(fA, min: 0) &&
        _validDays(vD) &&
        _validDays(vA, min: 0) &&
        fD! + fA! <= _maxDays &&
        vD! + vA! <= _maxDays;
    final ok = _valid(fr) && _valid(f) && _valid(v) && daysOk;
    return OpsSheetBody(
      title: tr(context, 'أسعار ومدد باقات الإعلانات', 'Ad plan prices & durations'),
      icon: Icons.workspace_premium_outlined,
      children: [
        OpsNote(tr(context,
            'التعديل بيتطبق على طول على الإعلانات وطلبات الترويج الجديدة بس؛ اللي اتعملت قبل كده بتكمل بمدتها وسعرها. المشرف المالي بيوصله إشعار للعلم.',
            'Applies at once to new ads and promotion requests only; earlier ones keep their terms. Finance is notified.')),
        _gap(14),
        OpsSectionTitle(tr(context, 'الباقة العادية', 'Standard plan')),
        _field(_free, tr(context, 'السعر (ج.م)', 'Price (EGP)'), decimal: true),
        if (fr != null && fr > 0) ...[
          _gap(6),
          OpsNote(tr(context, 'أي إعلان جديد على الباقة العادية مش هيتنشر غير بعد ما صاحبه يدفع السعر ده من محفظته.',
              'New free-plan ads are only published after the owner pays this price from their wallet.')),
        ],
        _gap(),
        _field(_freeDays, tr(context, 'مدة الإعلان (أيام)', 'Ad life (days)')),
        _gap(14),
        OpsSectionTitle(tr(context, 'باقة مميز', 'Featured')),
        _field(_featured, tr(context, 'السعر (ج.م)', 'Price (EGP)'), decimal: true),
        _gap(),
        _field(_featuredDays, tr(context, 'أيام الباقة', 'Plan days')),
        _gap(),
        _field(_featuredAfter, tr(context, 'بعدها يكمل كإعلان عادي (أيام)', 'Then standard for (days)')),
        _total(fD, fA),
        _gap(14),
        OpsSectionTitle(tr(context, 'باقة VIP', 'VIP')),
        _field(_vip, tr(context, 'السعر (ج.م)', 'Price (EGP)'), decimal: true),
        _gap(),
        _field(_vipDays, tr(context, 'أيام الباقة', 'Plan days')),
        _gap(),
        _field(_vipAfter, tr(context, 'بعدها يكمل كإعلان عادي (أيام)', 'Then standard for (days)')),
        _total(vD, vA),
        if (!daysOk) ...[
          _gap(),
          OpsNote(tr(context, 'أيام الباقة من 1 لـ $_maxDays، والأيام بعدها من 0، ومدة الإعلان كلها ما تزيدش عن $_maxDays يوم.',
              'Plan days 1-$_maxDays, days after from 0, whole life at most $_maxDays days.')),
        ],
      ],
      actions: [
        OpsButton(
          label: tr(context, 'احفظ', 'Save'),
          onPressed: ok
              ? () => Navigator.pop(
                    context,
                    _Plans(
                      free: fr!,
                      featured: f!,
                      vip: v!,
                      freeDays: frD!,
                      featuredDays: fD,
                      featuredAfterDays: fA,
                      vipDays: vD,
                      vipAfterDays: vA,
                    ),
                  )
              : null,
        ),
      ],
    );
  }
}
