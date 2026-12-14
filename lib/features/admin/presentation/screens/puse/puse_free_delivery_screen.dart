import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'package:barwah_app/core/di/injection_container.dart';
import 'package:barwah_app/core/network/json_read.dart';
import 'package:barwah_app/core/network/ops_api.dart';
import 'package:barwah_app/core/theme/app_colors.dart';
import 'package:barwah_app/core/widgets/ops_ui.dart';
import 'package:barwah_app/features/admin/data/admin_coupons_api.dart';
import 'package:barwah_app/features/admin/presentation/widgets/admin_remote.dart';
import 'package:barwah_app/features/finance/data/datasources/finance_gate_refs.dart';
import 'package:barwah_app/features/finance/presentation/widgets/finance_gate_badge.dart';

String _num(double v) => v == v.roundToDouble() ? v.toStringAsFixed(0) : v.toStringAsFixed(2);

/// Free delivery: off, every order, or the first orders of each user; with a
/// minimum order, a cap, and who pays (app wallet or the merchant). The courier
/// always gets the full fare.
class PuseFreeDeliveryScreen extends StatefulWidget {
  const PuseFreeDeliveryScreen({super.key});

  @override
  State<PuseFreeDeliveryScreen> createState() => _PuseFreeDeliveryScreenState();
}

class _PuseFreeDeliveryScreenState extends State<PuseFreeDeliveryScreen> {
  final _api = AdminCouponsApi(sl<OpsApi>());
  static const _modes = ['off', 'new_users', 'all'];

  final _orders = TextEditingController(text: '1');
  final _minSubTotal = TextEditingController();
  final _maxFee = TextEditingController();
  int _mode = 0;
  bool _merchantPays = false;
  bool _loading = true;
  bool _saving = false;
  String? _error;

  // Totals of the last 30 days.
  double _platformAmount = 0;
  double _merchantAmount = 0;
  int _orderCount = 0;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _orders.dispose();
    _minSubTotal.dispose();
    _maxFee.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    final r = await _api.freeDelivery();
    final summary = await _api.summary();
    await FinanceGateRefs.refresh();
    if (!mounted) return;
    summary.fold((_) {}, (s) {
      final fd = s.obj('freeDelivery');
      _platformAmount = fd.obj('platform').dbl('amount');
      _merchantAmount = fd.obj('merchant').dbl('amount');
      _orderCount = fd.obj('platform').integer('orders') + fd.obj('merchant').integer('orders');
    });
    r.fold(
      (f) => setState(() {
        _error = f.message;
        _loading = false;
      }),
      (d) => setState(() {
        _mode = _modes.indexOf(d.str('mode', 'off')).clamp(0, 2);
        _orders.text = '${d.integer('newUserOrders', 1)}';
        _minSubTotal.text = d.dbl('minSubTotal') > 0 ? _num(d.dbl('minSubTotal')) : '';
        _maxFee.text = d.dbl('maxFee') > 0 ? _num(d.dbl('maxFee')) : '';
        _merchantPays = d.str('fundedBy') == 'merchant';
        _loading = false;
      }),
    );
  }

  Future<void> _save() async {
    final count = int.tryParse(_orders.text.trim()) ?? 0;
    if (_modes[_mode] == 'new_users' && (count < 1 || count > 20)) {
      ScaffoldMessenger.maybeOf(context)?.showSnackBar(
          SnackBar(content: Text(tr(context, 'عدد الطلبات المجانية من 1 لـ 20', 'Free orders must be 1-20'))));
      return;
    }
    setState(() => _saving = true);
    final result = await _api.saveFreeDelivery({
      'mode': _modes[_mode],
      'newUserOrders': count < 1 ? 1 : count,
      'minSubTotal': double.tryParse(_minSubTotal.text.trim()) ?? 0,
      'maxFee': double.tryParse(_maxFee.text.trim()) ?? 0,
      'fundedBy': _merchantPays ? 'merchant' : 'platform',
    });
    if (!mounted) return;
    setState(() => _saving = false);
    showAdminResult(context, result);
    if (result.ok) _load();
  }

  @override
  Widget build(BuildContext context) {
    final digits = [FilteringTextInputFormatter.allow(RegExp(r'[0-9.]'))];
    final mode = _modes[_mode];
    return OpsPage(
      title: tr(context, 'التوصيل المجاني', 'Free delivery'),
      subtitle: tr(context, 'المندوب بياخد أجرته كاملة في كل الحالات', 'The courier always gets the full fare'),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : _error != null
              ? OpsErrorView(message: _error!, onRetry: _load)
              : ListView(
                  padding: const EdgeInsets.fromLTRB(14, 12, 14, 40),
                  children: [
                    FinanceGatePendingBanner(paths: const [AdminCouponsApi.freeDeliveryGatePath], onChanged: _load),
                    OpsStatsRow(tiles: [
                      OpsStatTile(value: '$_orderCount', label: tr(context, 'طلب آخر 30 يوم', 'orders, 30 days')),
                      OpsStatTile(value: _num(_platformAmount), label: tr(context, 'على التطبيق (ج.م)', 'App paid (EGP)'), color: AppColors.info),
                      OpsStatTile(value: _num(_merchantAmount), label: tr(context, 'على التجار (ج.م)', 'Merchants paid (EGP)'), color: AppColors.purple),
                    ]),
                    const SizedBox(height: 14),
                    OpsLabel(tr(context, 'التوصيل المجاني', 'Free delivery')),
                    OpsSegmented(
                      labels: [
                        tr(context, 'مقفول', 'Off'),
                        tr(context, 'لليوزر الجديد', 'New users'),
                        tr(context, 'كل الطلبات', 'All orders'),
                      ],
                      index: _mode,
                      onChanged: (i) => setState(() => _mode = i),
                    ),
                    if (mode == 'new_users') ...[
                      OpsField(
                        controller: _orders,
                        label: tr(context, 'أول كام طلب مجاني لكل يوزر', 'First how many orders are free'),
                        keyboardType: TextInputType.number,
                        inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                      ),
                      const SizedBox(height: 6),
                      OpsNote(tr(context,
                          'بيتحسب من طلبات اليوزر اللي مش ملغية: لو لغى طلب، الطلب المجاني بيرجعله.',
                          "Counted from the user's non-cancelled orders: a cancelled order gives the free one back.")),
                    ],
                    if (mode != 'off') ...[
                      OpsField(
                        controller: _minSubTotal,
                        label: tr(context, 'أقل قيمة منتجات (فاضي = من غير حد)', 'Minimum order (empty = none)'),
                        suffix: tr(context, 'ج.م', 'EGP'),
                        keyboardType: const TextInputType.numberWithOptions(decimal: true),
                        inputFormatters: digits,
                      ),
                      const SizedBox(height: 10),
                      OpsField(
                        controller: _maxFee,
                        label: tr(context, 'أقصى خصم على التوصيل (فاضي = التوصيل كله)', 'Max off the fee (empty = whole fee)'),
                        suffix: tr(context, 'ج.م', 'EGP'),
                        keyboardType: const TextInputType.numberWithOptions(decimal: true),
                        inputFormatters: digits,
                      ),
                      OpsSectionTitle(tr(context, 'مين يتحمّل رسوم التوصيل', 'Who pays the delivery fee')),
                      OpsSegmented(
                        labels: [tr(context, 'محفظة التطبيق', 'App wallet'), tr(context, 'التاجر', 'Merchant')],
                        index: _merchantPays ? 1 : 0,
                        onChanged: (i) => setState(() => _merchantPays = i == 1),
                      ),
                      OpsNote(_merchantPays
                          ? tr(context,
                              'الرسوم بتتخصم من أرباح التاجر على الطلب. لو الطلب من أكتر من بائع، أو البائع مش تاجر، محفظة التطبيق هي اللي بتتحمّل.',
                              "The fee comes out of the merchant's earnings on the order. Orders from several sellers, or from a non-merchant, are paid by the app wallet.")
                          : tr(context,
                              'الرسوم بتتسجل مصروف على محفظة التطبيق لما المندوب ياخد أجرته.',
                              'The fee is recorded as an app-wallet expense when the courier is paid.')),
                    ],
                    const SizedBox(height: 8),
                    OpsNote(tr(context,
                        'التغيير بيتبعت للموافقة: من الأدمن للمشرف المالي، ومن المشرف المالي للأدمن.',
                        'Changes go for approval: admin ↔ finance supervisor.')),
                    OpsButton(label: tr(context, 'ابعت للموافقة', 'Send for approval'), busy: _saving, onPressed: _saving ? null : _save),
                  ],
                ),
    );
  }
}
