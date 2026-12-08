import 'package:flutter/material.dart';

import 'package:barwah_app/core/network/json_read.dart';
import 'package:barwah_app/core/network/ops_api.dart';
import 'package:barwah_app/core/theme/app_colors.dart';
import 'package:barwah_app/core/widgets/ops_ui.dart';
import 'package:barwah_app/features/finance/data/datasources/finance_controls_api.dart';
import 'package:barwah_app/features/finance/presentation/screens/finance_approvals_screen.dart';
import 'package:barwah_app/features/finance/presentation/screens/finance_day_close_screen.dart';
import 'package:barwah_app/features/finance/presentation/screens/finance_live_tabs.dart';
import 'package:barwah_app/features/finance/presentation/screens/operating_expenses_screen.dart';
import 'package:barwah_app/features/finance/presentation/screens/payouts_screen.dart';
import 'package:barwah_app/features/finance/presentation/screens/platform_wallet_screen.dart';

/// تبويب «التقارير»: قفل اليوم، وكل التقارير والسجلات (إيرادات التطبيق، النسب، التحويلات،
/// المطابقة البنكية، المصروفات، سجل القرارات، طلباتي عند الأدمن، سجل الصرف).
class FinanceReportsTab extends StatefulWidget {
  const FinanceReportsTab({super.key});

  @override
  State<FinanceReportsTab> createState() => _FinanceReportsTabState();
}

class _FinanceReportsTabState extends State<FinanceReportsTab> with AutomaticKeepAliveClientMixin<FinanceReportsTab> {
  Map<String, dynamic>? _day;
  int _myPending = 0;

  @override
  bool get wantKeepAlive => true;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final api = FinanceControlsApi();
    final day = await OpsApi.guard(() => api.dayClose());
    final mine = await OpsApi.guard(() => api.approvals(mine: true));
    if (!mounted) return;
    setState(() {
      day.fold((_) {}, (d) => _day = d);
      mine.fold((_) {}, (l) => _myPending = l.length);
    });
  }

  Future<void> _open(Widget page) async {
    await pushPage<void>(context, page);
    if (mounted) _load();
  }

  Widget _wrap(String title, Widget tab) => OpsPage(title: title, body: tab);

  @override
  Widget build(BuildContext context) {
    super.build(context);
    final d = _day;
    final open = d?.strs('openDays') ?? const <String>[];
    return RefreshIndicator(
      onRefresh: _load,
      child: ListView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.fromLTRB(14, 12, 14, kOpsBottomGap),
        children: [
          OpsCard(
            onTap: () => _open(const FinanceDayCloseScreen()),
            borderColor: open.isNotEmpty ? AppColors.dangerBorder : null,
            child: Row(children: [
              Container(
                width: 44,
                height: 44,
                decoration: BoxDecoration(
                  color: open.isEmpty ? AppColors.successLight : AppColors.dangerLight,
                  borderRadius: BorderRadius.circular(14),
                ),
                child: Icon(Icons.lock_clock_outlined, color: open.isEmpty ? AppColors.successDark : AppColors.dangerDark),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(tr(context, 'قفل اليوم', 'Day close'), style: TextStyle(fontWeight: FontWeight.w800, color: AppColors.ink)),
                  Text(
                    d == null
                        ? tr(context, 'طابق رصيد البنك مع حركة اليوم', 'Match the bank with the day')
                        : open.isEmpty
                            ? tr(context, 'كل الأيام اللي فاتت مقفولة', 'All past days closed')
                            : tr(context, '${open.length} يوم مستني القفل', '${open.length} days to close'),
                    style: TextStyle(fontSize: 12.5, color: open.isEmpty ? AppColors.textSecondary : AppColors.dangerDark, fontWeight: FontWeight.w700),
                  ),
                ]),
              ),
              Icon(Icons.chevron_left, color: AppColors.textMuted),
            ]),
          ),
          OpsSectionTitle(tr(context, 'التقارير', 'Reports')),
          OpsCard(
            padding: EdgeInsets.zero,
            child: Column(children: [
              OpsMenuTile(
                icon: Icons.account_balance_outlined,
                title: tr(context, 'إيرادات التطبيق', 'Platform revenue'),
                hint: tr(context, 'محفظة التطبيق: عمولات، رسوم، مصروفات', 'Commissions, fees, expenses'),
                onTap: () => _open(const PlatformWalletScreen()),
              ),
              OpsMenuTile(
                icon: Icons.percent,
                title: tr(context, 'النسب والعمولات', 'Rates & commissions'),
                onTap: () => _open(_wrap(tr(context, 'النسب والعمولات', 'Rates & commissions'), const FinanceCommissionsTab())),
              ),
              OpsMenuTile(
                icon: Icons.sync_alt,
                title: tr(context, 'التحويلات', 'Transfers'),
                hint: tr(context, 'كل الفلوس اللي دخلت وخرجت', 'All money in and out'),
                onTap: () => _open(_wrap(tr(context, 'التحويلات', 'Transfers'), const FinanceTransfersTab())),
              ),
              OpsMenuTile(
                icon: Icons.fact_check_outlined,
                title: tr(context, 'المطابقة البنكية', 'Reconciliation'),
                onTap: () => _open(_wrap(tr(context, 'المطابقة البنكية', 'Reconciliation'), const FinanceReconciliationTab())),
              ),
              OpsMenuTile(
                icon: Icons.receipt_long_outlined,
                title: tr(context, 'مصروفات التشغيل', 'Operating expenses'),
                hint: tr(context, 'تسجيل، تعديل، إلغاء', 'Add, edit, void'),
                onTap: () => _open(const OperatingExpensesScreen()),
              ),
            ]),
          ),
          OpsSectionTitle(tr(context, 'السجلات', 'Logs')),
          OpsCard(
            padding: EdgeInsets.zero,
            child: Column(children: [
              OpsMenuTile(
                icon: Icons.outbox_outlined,
                title: tr(context, 'طلباتي عند الأدمن', 'My requests to admin'),
                hint: tr(context, 'تسويات، سحوبات فوق الحد، إلغاء مصروفات', 'Adjustments, large withdrawals, voids'),
                badge: _myPending == 0 ? null : _myPending,
                onTap: () => _open(const FinanceApprovalsScreen(mine: true)),
              ),
              OpsMenuTile(
                icon: Icons.history,
                title: tr(context, 'سجل الصرف', 'Payout history'),
                hint: tr(context, 'اللي اتنفذ واللي اترفض', 'Done and rejected'),
                onTap: () => _open(const PayoutsScreen()),
              ),
              OpsMenuTile(
                icon: Icons.history_edu,
                title: tr(context, 'سجل قرارات المالية', 'Finance activity'),
                onTap: () => _open(_wrap(tr(context, 'سجل قرارات المالية', 'Finance activity'), const FinanceActivityTab())),
              ),
            ]),
          ),
        ],
      ),
    );
  }
}
