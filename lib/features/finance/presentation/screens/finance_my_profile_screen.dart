import 'package:flutter/material.dart';

import 'package:barwah_app/core/di/injection_container.dart';
import 'package:barwah_app/core/network/json_read.dart';
import 'package:barwah_app/core/network/ops_api.dart';
import 'package:barwah_app/core/theme/app_colors.dart';
import 'package:barwah_app/core/widgets/ops_ui.dart';
import 'package:barwah_app/features/finance/presentation/screens/platform_wallet_screen.dart' show platformMoney;

/// بروفايل المشرف المالي (`GET api/FinancialSupervisor/me`): بياناته وإحصائيات قراراته
/// (الشهر ده وكل الوقت) ومتوسط وقت تنفيذ السحب، وتسجيل الخروج.
class FinanceMyProfileScreen extends StatefulWidget {
  const FinanceMyProfileScreen({super.key, required this.onLogout});

  final VoidCallback onLogout;

  @override
  State<FinanceMyProfileScreen> createState() => _FinanceMyProfileScreenState();
}

class _FinanceMyProfileScreenState extends State<FinanceMyProfileScreen> {
  Map<String, dynamic>? _data;
  String? _error;
  bool _allTime = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final r = await OpsApi.guard(() async => asJson(await sl<OpsApi>().get('api/FinancialSupervisor/me')));
    if (!mounted) return;
    r.fold((f) => setState(() => _error = f.message), (d) => setState(() {
          _data = d;
          _error = null;
        }));
  }

  Future<void> _logout() async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (c) => AlertDialog(
        title: Text(tr(context, 'تسجيل الخروج', 'Log out')),
        content: Text(tr(context, 'متأكد إنك عايز تخرج من الحساب؟', 'Log out of this account?')),
        actions: [
          TextButton(onPressed: () => Navigator.pop(c, false), child: Text(tr(context, 'رجوع', 'Back'))),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: AppColors.danger),
            onPressed: () => Navigator.pop(c, true),
            child: Text(tr(context, 'خروج', 'Log out')),
          ),
        ],
      ),
    );
    if (ok != true || !mounted) return;
    widget.onLogout();
  }

  @override
  Widget build(BuildContext context) {
    final d = _data;
    final s = d?.obj(_allTime ? 'allTime' : 'month') ?? const <String, dynamic>{};
    return OpsPage(
      title: tr(context, 'حسابي', 'My account'),
      subtitle: tr(context, 'المشرف المالي', 'Finance supervisor'),
      body: RefreshIndicator(
        onRefresh: _load,
        child: ListView(
          physics: const AlwaysScrollableScrollPhysics(),
          padding: const EdgeInsets.fromLTRB(14, 12, 14, 32),
          children: [
            if (d == null && _error == null)
              const Padding(padding: EdgeInsets.all(40), child: Center(child: CircularProgressIndicator()))
            else if (d == null)
              OpsErrorView(message: _error!, onRetry: _load)
            else ...[
              OpsCard(
                dark: true,
                child: Row(children: [
                  OpsAvatar(name: d.str('name'), size: 56, dark: true),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Text(d.str('name'), style: TextStyle(color: onDark, fontSize: 18, fontWeight: FontWeight.w800)),
                      if (d.str('email').isNotEmpty) Text(d.str('email'), style: TextStyle(color: onDarkMuted, fontSize: 12.5)),
                      if (d.str('phone').isNotEmpty) Text(d.str('phone'), style: TextStyle(color: onDarkMuted, fontSize: 12.5)),
                    ]),
                  ),
                ]),
              ),
              OpsSegmented(
                labels: [tr(context, 'الشهر ده', 'This month'), tr(context, 'كل الوقت', 'All time')],
                index: _allTime ? 1 : 0,
                onChanged: (i) => setState(() => _allTime = i == 1),
              ),
              OpsStatsRow(tiles: [
                OpsStatTile(value: '${s.integer('withdrawalsPaid')}', label: tr(context, 'سحب اتحوّل', 'Paid out')),
                OpsStatTile(value: '${s.integer('topUpsApproved')}', label: tr(context, 'شحن اتقبل', 'Top-ups')),
                OpsStatTile(value: '${s.integer('decisionsExecuted')}', label: tr(context, 'قرار اتنفذ', 'Decisions')),
              ]),
              const SizedBox(height: 10),
              OpsCard(
                child: Column(children: [
                  _row(tr(context, 'مبالغ السحب اللي حوّلتها', 'Withdrawals paid'), platformMoney(s.dbl('withdrawalsPaidAmount'))),
                  _row(tr(context, 'سحوبات رفضتها', 'Withdrawals rejected'), '${s.integer('withdrawalsRejected')}'),
                  _row(tr(context, 'مبالغ الشحن اللي اعتمدتها', 'Top-ups approved'), platformMoney(s.dbl('topUpsApprovedAmount'))),
                  _row(tr(context, 'شحن رفضته', 'Top-ups rejected'), '${s.integer('topUpsRejected')}'),
                  _row(tr(context, 'قرارات رفضتها', 'Decisions rejected'), '${s.integer('decisionsRejected')}'),
                  _row(tr(context, 'إيداعات عهدة أكدتها', 'Custody confirmed'), '${s.integer('custodyConfirmed')}'),
                  _row(tr(context, 'مصروفات سجلتها', 'Expenses recorded'), '${s.integer('expenses')} · ${platformMoney(s.dbl('expensesAmount'))}'),
                  if (d.dblOrNull('avgWithdrawalHours') != null)
                    _row(tr(context, 'متوسط وقت تنفيذ السحب (30 يوم)', 'Avg payout time (30d)'),
                        tr(context, '${d.dbl('avgWithdrawalHours')} ساعة', '${d.dbl('avgWithdrawalHours')} h')),
                ]),
              ),
              const SizedBox(height: 8),
              OpsButton(label: tr(context, 'تسجيل الخروج', 'Log out'), icon: Icons.logout, kind: OpsButtonKind.danger, onPressed: _logout),
            ],
          ],
        ),
      ),
    );
  }

  Widget _row(String label, String value) => Padding(
        padding: const EdgeInsets.symmetric(vertical: 5),
        child: Row(children: [
          Expanded(child: Text(label, style: TextStyle(fontSize: 13, color: AppColors.textSecondary))),
          Text(value, style: TextStyle(fontWeight: FontWeight.w800, color: AppColors.ink)),
        ]),
      );
}
