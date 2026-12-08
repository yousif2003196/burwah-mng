import 'package:flutter/material.dart';

import 'package:barwah_app/core/di/injection_container.dart';
import 'package:barwah_app/core/network/json_read.dart';
import 'package:barwah_app/core/network/ops_api.dart';
import 'package:barwah_app/core/widgets/ops_ui.dart';
import 'package:barwah_app/features/finance/presentation/widgets/finance_controls_sheets.dart';

/// أسعار باقات الإعلانات (المجانية / مميز / VIP): الأدمن العام بس، من غير موافقة المالية؛
/// المشرف المالي بيوصله إشعار بالسعر الجديد (`api/FinanceControls/promotion-prices`).
/// سعر الباقة المجانية أكبر من 0 يعني إن الإعلان الجديد ما يتنشرش غير بعد ما يتدفع.
Future<void> showPromotionPricesSheet(BuildContext context) async {
  final api = sl<OpsApi>();
  final current = await OpsApi.guard(() async => asJson(await api.get('api/FinanceControls/promotion-prices')));
  if (!context.mounted) return;
  final data = current.fold((f) {
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(f.message)));
    return null;
  }, (d) => d);
  if (data == null) return;
  final result = await showOpsSheet<({double free, double featured, double vip})>(
    context,
    (_) => _PricesSheet(free: data.dbl('free'), featured: data.dbl('featured'), vip: data.dbl('vip')),
  );
  if (result == null || !context.mounted) return;
  await runFinanceCall(
    context,
    () => api.put('api/FinanceControls/promotion-prices', {'free': result.free, 'featured': result.featured, 'vip': result.vip}),
  );
}

String _n(double v) => v == v.roundToDouble() ? v.toStringAsFixed(0) : v.toStringAsFixed(2);

bool _valid(double? v) => v != null && v >= 0 && v <= 100000;

class _PricesSheet extends StatefulWidget {
  const _PricesSheet({required this.free, required this.featured, required this.vip});

  final double free;
  final double featured;
  final double vip;

  @override
  State<_PricesSheet> createState() => _PricesSheetState();
}

class _PricesSheetState extends State<_PricesSheet> {
  late final _free = TextEditingController(text: _n(widget.free));
  late final _featured = TextEditingController(text: _n(widget.featured));
  late final _vip = TextEditingController(text: _n(widget.vip));

  @override
  void dispose() {
    _free.dispose();
    _featured.dispose();
    _vip.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final fr = parseMoney(_free.text);
    final f = parseMoney(_featured.text);
    final v = parseMoney(_vip.text);
    final ok = _valid(fr) && _valid(f) && _valid(v);
    const kb = TextInputType.numberWithOptions(decimal: true);
    return OpsSheetBody(
      title: tr(context, 'أسعار باقات الإعلانات', 'Ad plan prices'),
      icon: Icons.workspace_premium_outlined,
      children: [
        OpsNote(tr(context, 'السعر بيتغير على طول على الطلبات الجديدة، والمشرف المالي بيوصله إشعار للعلم بس.',
            'Applies at once to new purchases; finance is notified.')),
        const SizedBox(height: 8),
        OpsField(controller: _free, label: tr(context, 'الباقة المجانية (ج.م)', 'Free plan (EGP)'), keyboardType: kb, onChanged: (_) => setState(() {})),
        if (fr != null && fr > 0) ...[
          const SizedBox(height: 6),
          OpsNote(tr(context, 'أي إعلان جديد على الباقة المجانية مش هيتنشر غير بعد ما صاحبه يدفع السعر ده من محفظته.',
              'New free-plan ads are only published after the owner pays this price from their wallet.')),
        ],
        const SizedBox(height: 10),
        OpsField(controller: _featured, label: tr(context, 'باقة مميز (ج.م)', 'Featured (EGP)'), keyboardType: kb, onChanged: (_) => setState(() {})),
        const SizedBox(height: 10),
        OpsField(controller: _vip, label: tr(context, 'باقة VIP (ج.م)', 'VIP (EGP)'), keyboardType: kb, onChanged: (_) => setState(() {})),
      ],
      actions: [
        OpsButton(
          label: tr(context, 'احفظ', 'Save'),
          onPressed: ok ? () => Navigator.pop(context, (free: fr!, featured: f!, vip: v!)) : null,
        ),
      ],
    );
  }
}
