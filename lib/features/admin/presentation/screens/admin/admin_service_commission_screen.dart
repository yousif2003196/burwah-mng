import 'package:flutter/material.dart';

import 'package:barwah_app/core/di/injection_container.dart';
import 'package:barwah_app/core/network/json_read.dart';
import 'package:barwah_app/core/network/ops_api.dart';
import 'package:barwah_app/core/theme/app_colors.dart';
import 'package:barwah_app/core/widgets/brand_refresh_indicator.dart';
import 'package:barwah_app/core/widgets/ops_ui.dart';
import 'package:barwah_app/features/finance/data/datasources/finance_gate_refs.dart';
import 'package:barwah_app/features/finance/presentation/widgets/finance_controls_sheets.dart';
import 'package:barwah_app/features/finance/presentation/widgets/finance_gate_badge.dart';

/// Admin only: the app's share of services. A general percent (0–100) and a
/// percent per service section; the provider gets the customer's price less
/// it, and the share goes to the app's revenue once the job is confirmed.
/// A change applies to providers chosen from now on.
class AdminServiceCommissionScreen extends StatefulWidget {
  const AdminServiceCommissionScreen({super.key});

  @override
  State<AdminServiceCommissionScreen> createState() => _AdminServiceCommissionScreenState();
}

class _AdminServiceCommissionScreenState extends State<AdminServiceCommissionScreen> {
  static const _path = 'api/Admin/service-commission';
  OpsApi get _api => sl<OpsApi>();

  final _percent = TextEditingController();
  bool _loading = true;
  bool _saving = false;
  String? _error;
  Map<String, dynamic> _data = const {};
  final Map<int, double> _custom = {};

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _percent.dispose();
    super.dispose();
  }

  static String _num(double v) => v == v.roundToDouble() ? v.toStringAsFixed(0) : v.toStringAsFixed(2);
  static bool _valid(double? p) => p != null && p >= 0 && p <= 100;

  Future<void> _load() async {
    setState(() {
      _loading = _data.isEmpty;
      _error = null;
    });
    final r = await OpsApi.guard(() async => asJson(await _api.get(_path)));
    await FinanceGateRefs.refresh();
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
        _custom
          ..clear()
          ..addEntries(data
              .objs('subCategories')
              .where((s) => s.flag('custom'))
              .map((s) => MapEntry(s.integer('subCategoryId'), s.dbl('percent'))));
      }),
    );
  }

  void _toast(String text) =>
      ScaffoldMessenger.maybeOf(context)?.showSnackBar(SnackBar(content: Text(text), backgroundColor: AppColors.danger));

  Future<void> _save() async {
    final percent = double.tryParse(_percent.text.trim());
    if (!_valid(percent)) {
      _toast(tr(context, 'النسبة لازم تكون من 0% لـ 100%', 'Percent must be 0–100%'));
      return;
    }
    setState(() => _saving = true);
    // التعديل بيروح طلب للمشرف المالي (FinanceGate): الرسالة بلون معلومة والبانر بيوضح إنه مستني.
    await runFinanceCall(
      context,
      () => _api.put(_path, {
        'percent': percent,
        'subCategories': [
          for (final e in _custom.entries) {'subCategoryId': e.key, 'percent': e.value},
        ],
      }),
    );
    if (!mounted) return;
    setState(() => _saving = false);
    _load();
  }

  Future<void> _edit(Map<String, dynamic> s) async {
    final id = s.integer('subCategoryId');
    final controller = TextEditingController(text: _custom.containsKey(id) ? _num(_custom[id]!) : '');
    final result = await showOpsSheet<({bool clear, double? value})>(
      context,
      (ctx) => Padding(
        padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(ctx).bottom),
        child: OpsSheetBody(
          title: tr(ctx, 'نسبة «${s.str('name')}»', '${s.str('name')} rate'),
          subtitle: tr(ctx, 'من 0% لـ 100%. فاضي = النسبة العامة', '0–100%. Empty = general rate'),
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
    if (result == null || !mounted) return;
    if (result.clear || (result.value == null)) {
      setState(() => _custom.remove(id));
      return;
    }
    if (!_valid(result.value)) {
      _toast(tr(context, 'النسبة لازم تكون من 0% لـ 100%', 'Percent must be 0–100%'));
      return;
    }
    setState(() => _custom[id] = result.value!);
  }

  @override
  Widget build(BuildContext context) {
    final general = double.tryParse(_percent.text.trim()) ?? 0;
    final subs = _data.objs('subCategories');
    return OpsPage(
      title: tr(context, 'نسبة التطبيق من الخدمات', 'App share of services'),
      subtitle: tr(context, 'من سعر العميل، والمقدم بياخد الباقي', "Of the customer's price; the provider gets the rest"),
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
              FinanceGatePendingBanner(paths: const [_path], onChanged: _load),
              OpsStatsRow(tiles: [
                OpsStatTile(
                  label: tr(context, 'إيراد آخر ${_data.integer('days')} يوم', 'Revenue, ${_data.integer('days')} days'),
                  value: money(_data.dbl('totalRevenue')),
                  highlighted: true,
                ),
                OpsStatTile(label: tr(context, 'خدمة اتأكدت', 'Confirmed jobs'), value: '${_data.integer('totalJobs')}'),
              ]),
              const SizedBox(height: 12),
              OpsCard(
                child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                  OpsField(
                    label: tr(context, 'النسبة العامة', 'General percent'),
                    controller: _percent,
                    keyboardType: const TextInputType.numberWithOptions(decimal: true),
                    suffix: '%',
                    onChanged: (_) => setState(() {}),
                  ),
                  const SizedBox(height: 8),
                  OpsNote(
                    tr(
                      context,
                      'مثال: لو العميل كتب 1000 والنسبة ${_num(general)}% المقدم بيشوف ${_num(1000 * (100 - general) / 100)} ليه. '
                          'المبلغ بيتحجز من محفظة العميل وقت اختيار المقدم، ولما الخدمة تتأكد المقدم بياخد نصيبه والنسبة بتدخل مالية التطبيق. '
                          'التغيير بيسري على المقدمين اللي هيتختاروا من دلوقتي.',
                      'Example: a customer price of 1000 at ${_num(general)}% shows the provider ${_num(1000 * (100 - general) / 100)}. '
                          "The price is held from the customer's wallet when a provider is chosen; on confirmation the provider gets his part and the share goes to the app. "
                          'Applies to providers chosen from now on.',
                    ),
                    margin: EdgeInsets.zero,
                  ),
                ]),
              ),
              const SizedBox(height: 6),
              OpsSectionTitle(tr(context, 'نسب الأقسام', 'Section rates'),
                  trailing: Text(tr(context, '${_custom.length} خاصة', '${_custom.length} custom'),
                      style: TextStyle(fontSize: 12, color: AppColors.textMuted))),
              if (subs.isEmpty)
                OpsEmpty(text: tr(context, 'مفيش أقسام خدمات', 'No service sections'), icon: Icons.category_outlined)
              else
                for (final s in subs) _row(s, general),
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

  Widget _row(Map<String, dynamic> s, double general) {
    final id = s.integer('subCategoryId');
    final custom = _custom.containsKey(id);
    final p = custom ? _custom[id]! : general;
    return OpsCard(
      onTap: () => _edit(s),
      borderColor: custom ? AppColors.infoBorder : null,
      child: Row(children: [
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(s.str('name'), style: TextStyle(fontWeight: FontWeight.w800, fontSize: 14, color: AppColors.ink)),
            if (s.integer('jobs') > 0)
              Text(tr(context, '${s.integer('jobs')} خدمة · ${money(s.dbl('revenue'))}', '${s.integer('jobs')} jobs · ${money(s.dbl('revenue'))}'),
                  style: TextStyle(fontSize: 11.5, color: AppColors.textMuted)),
          ]),
        ),
        OpsBadge('${_num(p)}%', tone: custom ? OpsTone.info : OpsTone.neutral),
        const SizedBox(width: 6),
        Text(custom ? tr(context, 'خاصة', 'Custom') : tr(context, 'العامة', 'General'),
            style: TextStyle(fontSize: 11, color: AppColors.textMuted)),
      ]),
    );
  }
}
