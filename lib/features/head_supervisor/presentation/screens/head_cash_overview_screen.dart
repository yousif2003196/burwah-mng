import 'package:flutter/material.dart';

import 'package:barwah_app/core/di/injection_container.dart';
import 'package:barwah_app/core/network/json_read.dart';
import 'package:barwah_app/core/network/ops_api.dart';
import 'package:barwah_app/core/theme/app_colors.dart';
import 'package:barwah_app/core/widgets/brand_refresh_indicator.dart';
import 'package:barwah_app/core/widgets/ops_ui.dart';

/// المدير التنفيذي: الكاش اللي مع المناديب وعهد مشرفين المناديب في كل
/// محافظة (من بداية نظام العهدة). لكل محافظة: إجمالي كاش المناديب، واللي عدّوا
/// حدّهم أو قربوا منه، وأعلى 5 مناديب، وعهدة كل مشرف والإيداعات اللي بتتراجع.
class HeadCashOverviewScreen extends StatefulWidget {
  const HeadCashOverviewScreen({super.key});

  @override
  State<HeadCashOverviewScreen> createState() => _HeadCashOverviewScreenState();
}

class _HeadCashOverviewScreenState extends State<HeadCashOverviewScreen> {
  OpsApi get _api => sl<OpsApi>();

  bool _loading = true;
  String? _error;
  Map<String, dynamic> _data = const {};
  final Set<int> _open = {};

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() {
      _loading = _data.isEmpty;
      _error = null;
    });
    final r = await OpsApi.guard(() async => asJson(await _api.get('api/BossOfSupervisor/oversight/cash')));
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

  @override
  Widget build(BuildContext context) {
    final totals = _data.obj('totals');
    final govs = _data.objs('governorates');
    final since = totals.date('since');
    return OpsPage(
      title: tr(context, 'الكاش مع المناديب', 'Couriers cash'),
      subtitle: since == null
          ? null
          : tr(context, 'من بداية نظام العهدة ${dateOf(since)}', 'Since custody started ${dateOf(since)}'),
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
                    label: tr(context, 'مع المناديب', 'With couriers'),
                    value: money(totals.dbl('couriersCash')),
                    highlighted: true),
                OpsStatTile(
                    label: tr(context, 'عهد المشرفين', 'Supervisors custody'), value: money(totals.dbl('supervisorsCustody'))),
              ]),
              const SizedBox(height: 8),
              OpsStatsRow(tiles: [
                OpsStatTile(
                    label: tr(context, 'إيداعات بتتراجع', 'Deposits in review'), value: money(totals.dbl('pendingDeposits'))),
                OpsStatTile(
                    label: tr(context, 'مناديب عدّوا الحد', 'Couriers over limit'),
                    value: '${totals.integer('overLimit')}',
                    color: totals.integer('overLimit') > 0 ? AppColors.danger : null),
              ]),
              const SizedBox(height: 14),
              if (govs.isEmpty)
                OpsEmpty(text: tr(context, 'مفيش كاش مع حد دلوقتي', 'No cash outstanding'), icon: Icons.savings_outlined)
              else
                for (final g in govs) _governorate(g),
            ],
          ],
        ),
      ),
    );
  }

  Widget _governorate(Map<String, dynamic> g) {
    final key = g.intOrNull('governorateId') ?? -1;
    final open = _open.contains(key);
    final over = g.integer('overLimit');
    final near = g.integer('nearLimit');
    return OpsCard(
      onTap: () => setState(() => open ? _open.remove(key) : _open.add(key)),
      borderColor: over > 0 ? AppColors.dangerBorder : null,
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Row(children: [
          Expanded(
            child: Text(g.str('governorate'), style: TextStyle(fontWeight: FontWeight.w800, fontSize: 15, color: AppColors.ink)),
          ),
          Icon(open ? Icons.expand_less : Icons.expand_more, color: AppColors.textMuted),
        ]),
        const SizedBox(height: 6),
        Wrap(spacing: 6, runSpacing: 6, children: [
          OpsBadge(tr(context, 'مع ${g.integer('couriersWithCash')} مندوب: ${money(g.dbl('couriersCash'))}',
              '${g.integer('couriersWithCash')} couriers: ${money(g.dbl('couriersCash'))}'), icon: Icons.delivery_dining_outlined),
          OpsBadge(tr(context, 'عهد المشرفين: ${money(g.dbl('supervisorsCustody'))}', 'Custody: ${money(g.dbl('supervisorsCustody'))}'),
              tone: OpsTone.info, icon: Icons.account_balance_wallet_outlined),
          if (g.dbl('pendingDeposits') > 0)
            OpsBadge(tr(context, 'بتتراجع: ${money(g.dbl('pendingDeposits'))}', 'In review: ${money(g.dbl('pendingDeposits'))}'),
                tone: OpsTone.neutral),
          if (over > 0) OpsBadge(tr(context, '$over عدّوا الحد', '$over over limit'), tone: OpsTone.danger),
          if (near > 0) OpsBadge(tr(context, '$near قربوا من الحد', '$near near limit'), tone: OpsTone.warning),
        ]),
        if (open) ...[
          const SizedBox(height: 10),
          if (g.objs('topCouriers').isNotEmpty) ...[
            Text(tr(context, 'أعلى المناديب كاش', 'Top couriers by cash'),
                style: TextStyle(fontWeight: FontWeight.w700, fontSize: 12.5, color: AppColors.ink)),
            for (final c in g.objs('topCouriers'))
              Padding(
                padding: const EdgeInsets.only(top: 6),
                child: Row(children: [
                  Expanded(
                    child: Text('${c.str('name')}${c.str('phone').isNotEmpty ? ' · ${c.str('phone')}' : ''}',
                        style: TextStyle(fontSize: 12.5, color: AppColors.textSecondary)),
                  ),
                  Text(
                    c.dbl('limit') > 0 ? '${money(c.dbl('cash'))} / ${money(c.dbl('limit'))}' : money(c.dbl('cash')),
                    style: TextStyle(
                      fontSize: 12.5,
                      fontWeight: FontWeight.w800,
                      color: c.flag('overLimit') ? AppColors.danger : AppColors.ink,
                    ),
                  ),
                ]),
              ),
            const SizedBox(height: 10),
          ],
          Text(tr(context, 'مشرفين المناديب', 'Couriers supervisors'),
              style: TextStyle(fontWeight: FontWeight.w700, fontSize: 12.5, color: AppColors.ink)),
          if (g.objs('supervisors').isEmpty)
            Padding(
              padding: const EdgeInsets.only(top: 6),
              child: Text(tr(context, 'مفيش مشرف مناديب في المحافظة دي', 'No couriers supervisor here'),
                  style: TextStyle(fontSize: 12, color: AppColors.danger)),
            )
          else
            for (final s in g.objs('supervisors'))
              Padding(
                padding: const EdgeInsets.only(top: 6),
                child: Row(children: [
                  Expanded(
                    child: Text(
                      '${s.str('name')}${s.flag('frozen') ? tr(context, ' (موقوف)', ' (suspended)') : ''}',
                      style: TextStyle(fontSize: 12.5, color: AppColors.textSecondary),
                    ),
                  ),
                  Text(
                    s.dbl('pendingDeposits') > 0
                        ? tr(context, '${money(s.dbl('onHand'))} · بتتراجع ${money(s.dbl('pendingDeposits'))}',
                            '${money(s.dbl('onHand'))} · ${money(s.dbl('pendingDeposits'))} in review')
                        : money(s.dbl('onHand')),
                    style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w800, color: AppColors.ink),
                  ),
                ]),
              ),
        ],
      ]),
    );
  }
}
