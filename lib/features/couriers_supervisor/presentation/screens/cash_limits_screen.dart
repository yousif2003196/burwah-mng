import 'package:flutter/material.dart';

import 'package:barwah_app/core/state/remote_cubit.dart';
import 'package:barwah_app/core/theme/app_colors.dart';
import 'package:barwah_app/core/widgets/ops_ui.dart';
import 'package:barwah_app/features/couriers_supervisor/domain/entities/couriers_entities.dart';
import 'package:barwah_app/features/couriers_supervisor/presentation/widgets/cs_common.dart';

/// Cash limits (CashLimit.png, the owner's approved layout): general limit,
/// alert percent, stop-at-limit switch, per-courier limits that override it.
/// Every change notifies the affected couriers and goes to the decision log.
class CashLimitsScreen extends StatefulWidget {
  const CashLimitsScreen({super.key});

  @override
  State<CashLimitsScreen> createState() => _CashLimitsScreenState();
}

class _CashLimitsScreenState extends State<CashLimitsScreen> {
  late final _cubit = RemoteCubit<CashLimits>(csRepo.cashLimits)..load();
  final _general = TextEditingController();
  int _alert = 80;
  bool _stop = true;
  bool _seeded = false;
  bool _busy = false;

  @override
  void dispose() {
    _cubit.close();
    _general.dispose();
    super.dispose();
  }

  void _seed(CashLimits l) {
    if (_seeded) return;
    _seeded = true;
    _general.text = l.generalLimit.toStringAsFixed(0);
    _alert = l.alertPercent;
    _stop = l.stopCashAtLimit;
  }

  Future<void> _save() async {
    final limit = double.tryParse(_general.text.trim());
    if (limit == null || limit <= 0) return;
    setState(() => _busy = true);
    await perform(context, csRepo.saveCashPolicy(generalLimit: limit, alertPercent: _alert, stopAtLimit: _stop));
    if (mounted) setState(() => _busy = false);
  }

  Future<void> _editCourier(CourierLimit c) async {
    final controller = TextEditingController(text: c.limit?.toStringAsFixed(0) ?? '');
    final result = await showOpsSheet<({bool clear, double? value})>(
      context,
      (sheet) => OpsSheetBody(
        title: tr(context, 'حد خاص لـ ${c.name}', 'Custom limit for ${c.name}'),
        subtitle: tr(context, 'معاه دلوقتي ${money(c.cashInHand)}', 'Holding ${money(c.cashInHand)}'),
        icon: Icons.speed_outlined,
        children: [
          OpsField(
            label: tr(context, 'الحد', 'Limit'),
            controller: controller,
            keyboardType: const TextInputType.numberWithOptions(decimal: true),
            suffix: tr(context, 'ج', 'EGP'),
            required: true,
          ),
        ],
        actions: [
          if (c.limit != null)
            OpsButton(
              label: tr(context, 'يرجع للحد العام', 'Use general limit'),
              kind: OpsButtonKind.outline,
              onPressed: () => Navigator.of(sheet).pop((clear: true, value: null)),
            ),
          const SizedBox(height: 8),
          OpsButton(
            label: tr(context, 'حفظ', 'Save'),
            onPressed: () {
              final v = double.tryParse(controller.text.trim());
              if (v != null && v > 0) Navigator.of(sheet).pop((clear: false, value: v));
            },
          ),
        ],
      ),
    );
    controller.dispose();
    if (result == null || !mounted) return;
    if (await perform(context, csRepo.setCourierLimit(c.courierId, result.clear ? null : result.value))) _cubit.load();
  }

  Future<void> _addCourier(CashLimits l) async {
    final picked = await showOpsSheet<CourierLimit>(
      context,
      (sheet) => OpsSheetBody(
        title: tr(context, 'اختار المندوب', 'Choose a courier'),
        icon: Icons.person_search_outlined,
        children: [
          for (final c in l.couriers.where((c) => !l.overrides.any((o) => o.courierId == c.courierId)))
            ListTile(
              contentPadding: EdgeInsets.zero,
              leading: OpsAvatar(name: c.name, image: c.image, size: 38),
              title: Text(c.name),
              subtitle: Text(tr(context, 'معاه ${money(c.cashInHand)}', 'Holding ${money(c.cashInHand)}')),
              onTap: () => Navigator.of(sheet).pop(c),
            ),
        ],
      ),
    );
    if (picked != null && mounted) await _editCourier(picked);
  }

  @override
  Widget build(BuildContext context) {
    return OpsPage(
      title: tr(context, 'حدود العهدة', 'Cash limits'),
      subtitle: tr(context, 'أقصى مبلغ كاش يفضل مع المندوب', 'Max cash a courier may hold'),
      body: OpsRemoteList<CashLimits>(
        cubit: _cubit,
        builder: (context, l) {
          _seed(l);
          return [
            OpsCard(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                OpsSectionTitle(tr(context, 'الحد العام لكل المناديب', 'General limit for all couriers')),
                TextField(
                  controller: _general,
                  keyboardType: const TextInputType.numberWithOptions(decimal: true),
                  style: TextStyle(fontSize: 24, fontWeight: FontWeight.w800, color: AppColors.ink),
                  decoration: InputDecoration(
                    suffixText: tr(context, 'ج', 'EGP'),
                    border: OutlineInputBorder(borderRadius: BorderRadius.circular(18)),
                  ),
                ),
                const SizedBox(height: 12),
                Row(children: [
                  Expanded(child: Text(tr(context, 'تنبيه للمندوب لما يوصل لـ', 'Alert the courier at'))),
                  DropdownButton<int>(
                    value: const [50, 60, 70, 80, 90].contains(_alert) ? _alert : 80,
                    underline: const SizedBox.shrink(),
                    items: [for (final p in const [50, 60, 70, 80, 90]) DropdownMenuItem(value: p, child: Text('$p%'))],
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
              ]),
            ),
            OpsSectionTitle(
              tr(context, 'حدود خاصة', 'Custom limits'),
              trailing: Text(tr(context, 'بتغطّي على الحد العام', 'Override the general limit'),
                  style: TextStyle(fontSize: 12, color: AppColors.textMuted)),
            ),
            if (l.overrides.isNotEmpty)
              OpsCard(
                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
                child: Column(children: [
                  for (final c in l.overrides)
                    ListTile(
                      contentPadding: EdgeInsets.zero,
                      leading: OpsAvatar(name: c.name, image: c.image, size: 40),
                      title: Text(c.name, style: const TextStyle(fontWeight: FontWeight.w700)),
                      subtitle: Text(tr(context, 'معاه ${money(c.cashInHand)}', 'Holding ${money(c.cashInHand)}')),
                      trailing: Row(mainAxisSize: MainAxisSize.min, children: [
                        Text(money(c.limit ?? 0), style: const TextStyle(fontWeight: FontWeight.w800)),
                        TextButton(onPressed: () => _editCourier(c), child: Text(tr(context, 'تعديل', 'Edit'))),
                      ]),
                    ),
                ]),
              ),
            OpsButton(label: tr(context, '+ حد خاص لمندوب', '+ Custom limit for a courier'), kind: OpsButtonKind.outline, onPressed: () => _addCourier(l)),
            const SizedBox(height: 12),
            OpsNote(tr(context, 'أي تغيير في الحدود بيوصل للمناديب كإشعار ويتسجّل في سجل قراراتك.',
                'Any change notifies the couriers and is saved in your decision log.')),
            OpsButton(label: tr(context, 'حفظ', 'Save'), busy: _busy, onPressed: _busy ? null : _save),
          ];
        },
      ),
    );
  }
}
