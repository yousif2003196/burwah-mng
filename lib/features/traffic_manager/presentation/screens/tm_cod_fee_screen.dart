import 'package:flutter/material.dart';

import 'package:barwah_app/core/di/injection_container.dart';
import 'package:barwah_app/core/network/json_read.dart';
import 'package:barwah_app/core/network/ops_api.dart';
import 'package:barwah_app/core/theme/app_colors.dart';
import 'package:barwah_app/core/widgets/brand_refresh_indicator.dart';
import 'package:barwah_app/core/widgets/ops_ui.dart';

/// مدير الحركة: رسوم الدفع عند الاستلام في محافظته (عرض بس) وإجماليها،
/// ويقدر يطلب تغيير النسبة من المدير التنفيذي (طلب واحد كل 24 ساعة).
class TmCodFeeScreen extends StatefulWidget {
  const TmCodFeeScreen({super.key});

  @override
  State<TmCodFeeScreen> createState() => _TmCodFeeScreenState();
}

class _TmCodFeeScreenState extends State<TmCodFeeScreen> {
  OpsApi get _api => sl<OpsApi>();

  bool _loading = true;
  String? _error;
  Map<String, dynamic> _data = const {};

  @override
  void initState() {
    super.initState();
    _load();
  }

  static String _num(double v) => v == v.roundToDouble() ? v.toStringAsFixed(0) : v.toStringAsFixed(2);

  Future<void> _load() async {
    setState(() {
      _loading = _data.isEmpty;
      _error = null;
    });
    final r = await OpsApi.guard(() async => asJson(await _api.get('api/TrafficManager/cod-fee')));
    if (!mounted) return;
    r.fold(
      (f) => setState(() {
        _loading = false;
        _error = f.message;
      }),
      (data) => setState(() {
        _loading = false;
        _data = data;
      }),
    );
  }

  Future<void> _request() async {
    final percent = TextEditingController();
    final note = TextEditingController();
    final min = _data.dbl('minPercent', 2);
    final max = _data.dbl('maxPercent', 15);
    final send = await showOpsSheet<bool>(
      context,
      (ctx) => Padding(
        padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(ctx).bottom),
        child: OpsSheetBody(
          title: tr(ctx, 'طلب تغيير النسبة', 'Request a new rate'),
          subtitle: tr(ctx, 'الطلب بيروح للمدير التنفيذي. 0 = مفيش رسوم، أو من ${_num(min)}% لـ ${_num(max)}%',
              'Goes to the executive manager. 0 = no fee, or ${_num(min)}%–${_num(max)}%'),
          icon: Icons.percent_rounded,
          children: [
            OpsField(
              label: tr(ctx, 'النسبة المطلوبة', 'Requested percent'),
              controller: percent,
              keyboardType: const TextInputType.numberWithOptions(decimal: true),
              suffix: '%',
              required: true,
            ),
            const SizedBox(height: 10),
            OpsField(
              label: tr(ctx, 'السبب', 'Reason'),
              controller: note,
              maxLines: 3,
              required: true,
            ),
          ],
          actions: [
            OpsButton(label: tr(ctx, 'ابعت الطلب', 'Send request'), onPressed: () => Navigator.pop(ctx, true)),
          ],
        ),
      ),
    );
    final p = double.tryParse(percent.text.trim());
    final reason = note.text.trim();
    percent.dispose();
    note.dispose();
    if (send != true || !mounted) return;
    if (p == null) {
      ScaffoldMessenger.maybeOf(context)?.showSnackBar(
          SnackBar(content: Text(tr(context, 'اكتب النسبة', 'Enter the percent')), backgroundColor: AppColors.danger));
      return;
    }
    final ok = await runAction(context, () async {
      final r = await OpsApi.guard(() => _api.post('api/TrafficManager/cod-fee/request', {'percent': p, 'note': reason}));
      return r.fold((f) => (ok: false, message: f.message), (res) => (ok: true, message: res.message));
    });
    if (ok && mounted) _load();
  }

  @override
  Widget build(BuildContext context) {
    final percent = _data.dbl('percent');
    final last = _data.obj('lastRequest');
    return OpsPage(
      title: tr(context, 'رسوم الدفع عند الاستلام', 'Cash on delivery fee'),
      subtitle: _data.str('governorate').isEmpty ? null : tr(context, 'محافظة ${_data.str('governorate')}', _data.str('governorate')),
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
                  label: tr(context, 'النسبة الحالية', 'Current rate'),
                  value: percent <= 0 ? tr(context, 'مفيش', 'None') : '${_num(percent)}%',
                  highlighted: true,
                ),
                OpsStatTile(
                  label: tr(context, 'طلبات آخر ${_data.integer('days')} يوم', 'Orders, ${_data.integer('days')} days'),
                  value: '${_data.integer('orders')}',
                ),
                OpsStatTile(label: tr(context, 'إجمالي الرسوم', 'Total fees'), value: money(_data.dbl('fees'))),
              ]),
              const SizedBox(height: 12),
              OpsNote(
                tr(
                  context,
                  '${_data.flag('custom') ? 'نسبة خاصة بمحافظتك' : 'النسبة العامة'} من قيمة المنتجات (من غير التوصيل)، '
                      'بيدفعها العميل كاش مع الطلب. المندوب بياخد ${_num(_data.dbl('courierSharePercent'))}% منها والباقي للتطبيق. '
                      'المدير التنفيذي هو اللي بيحددها.',
                  '${_data.flag('custom') ? 'A rate set for your governorate' : 'The general rate'} on the products (delivery excluded), '
                      'paid in cash with the order. The courier gets ${_num(_data.dbl('courierSharePercent'))}% of it, the rest goes to the app. '
                      'Set by the executive manager.',
                ),
              ),
              if (last.isNotEmpty)
                OpsCard(
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Text(tr(context, 'آخر طلب بعته', 'Your last request'),
                        style: TextStyle(fontWeight: FontWeight.w700, fontSize: 12.5, color: AppColors.ink)),
                    const SizedBox(height: 4),
                    Text(last.str('subject'), style: TextStyle(fontSize: 12.5, color: AppColors.textSecondary)),
                    if (last.str('details').isNotEmpty)
                      Text(last.str('details'), style: TextStyle(fontSize: 12, color: AppColors.textMuted)),
                    Text(ago(context, last.date('createdAt')), style: TextStyle(fontSize: 11, color: AppColors.textMuted)),
                  ]),
                ),
              const SizedBox(height: 8),
              OpsButton(
                label: tr(context, 'اطلب تغيير النسبة', 'Request a change'),
                icon: Icons.edit_note_rounded,
                kind: OpsButtonKind.tonal,
                onPressed: _data.intOrNull('governorateId') == null ? null : _request,
              ),
            ],
          ],
        ),
      ),
    );
  }
}
