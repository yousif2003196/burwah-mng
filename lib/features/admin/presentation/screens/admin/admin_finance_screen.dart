import 'package:flutter/material.dart';

import 'package:barwah_app/features/finance/presentation/screens/service_disputes_screen.dart';
import 'package:barwah_app/features/couriers_supervisor/presentation/screens/courier_order_review_screen.dart';
import 'package:barwah_app/features/products_unified/presentation/screens/deal_review_screen.dart';
import 'package:barwah_app/features/finance/presentation/screens/finance_gate_screen.dart';
import 'package:barwah_app/features/finance/presentation/widgets/promotion_prices_sheet.dart';
import 'package:barwah_app/core/network/json_read.dart';
import 'package:barwah_app/core/network/ops_api.dart';
import 'package:barwah_app/core/theme/app_colors.dart';
import 'package:barwah_app/core/widgets/ops_ui.dart';
import 'package:barwah_app/features/admin/presentation/screens/admin/admin_custody_account_screen.dart';
import 'package:barwah_app/features/finance/presentation/screens/custody_deposits_screen.dart';
import 'package:barwah_app/features/finance/data/datasources/finance_controls_api.dart';
import 'package:barwah_app/features/finance/presentation/screens/admin_finance_controls.dart';
import 'package:barwah_app/features/finance/presentation/screens/admin_rates_screen.dart';
import 'package:barwah_app/features/finance/presentation/screens/finance_accounts_screen.dart';
import 'package:barwah_app/features/finance/presentation/screens/finance_approvals_screen.dart';
import 'package:barwah_app/features/finance/presentation/screens/finance_day_close_screen.dart';
import 'package:barwah_app/features/finance/presentation/screens/finance_live_tabs.dart';
import 'package:barwah_app/features/finance/presentation/screens/payouts_screen.dart';
import 'package:barwah_app/features/finance/presentation/screens/platform_wallet_screen.dart';
import 'package:barwah_app/features/finance/presentation/widgets/finance_controls_sheets.dart';

/// المالية عند الأدمن، من السيرفر (`api/FinanceControls/summary`): اللي مستني قرارك
/// (تسويات، سحوبات فوق الحد، إلغاء مصروفات)، أداء المالية في الشهر، والتحكمات:
/// الإعدادات المالية، إيقاف السحوبات، طرق التحويل، والتعليقات.
class AdminFinanceScreen extends StatefulWidget {
  const AdminFinanceScreen({super.key});

  @override
  State<AdminFinanceScreen> createState() => _AdminFinanceScreenState();
}

class _AdminFinanceScreenState extends State<AdminFinanceScreen> with AutomaticKeepAliveClientMixin<AdminFinanceScreen> {
  final _api = FinanceControlsApi();
  Map<String, dynamic>? _data;
  bool _loading = true;
  String? _error;

  @override
  bool get wantKeepAlive => true;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() {
      _loading = _data == null;
      _error = null;
    });
    final r = await OpsApi.guard(() => _api.summary());
    if (!mounted) return;
    r.fold(
      (f) => setState(() {
        _error = f.message;
        _loading = false;
      }),
      (d) => setState(() {
        _data = d;
        _loading = false;
      }),
    );
  }

  Future<void> _open(Widget page) async {
    await pushPage<void>(context, page);
    if (mounted) _load();
  }

  Future<void> _togglePause(bool paused) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (c) => AlertDialog(
        title: Text(paused ? tr(context, 'إيقاف السحوبات', 'Pause withdrawals') : tr(context, 'رجوع السحوبات', 'Resume withdrawals')),
        content: Text(paused
            ? tr(context, 'المالية مش هتقدر تنفّذ أي سحب لحد ما ترجّعه. الناس هتقدر تطلب عادي.', 'Finance cannot execute withdrawals until resumed.')
            : tr(context, 'المالية هترجع تنفّذ السحوبات.', 'Finance can execute withdrawals again.')),
        actions: [
          TextButton(onPressed: () => Navigator.pop(c, false), child: Text(tr(context, 'رجوع', 'Back'))),
          FilledButton(onPressed: () => Navigator.pop(c, true), child: Text(tr(context, 'تأكيد', 'Confirm'))),
        ],
      ),
    );
    if (ok != true || !mounted) return;
    final done = await runFinanceCall(context, () => _api.saveSettings({'withdrawalsPaused': paused}));
    if (done != null && mounted) _load();
  }

  @override
  Widget build(BuildContext context) {
    super.build(context);
    final d = _data;
    if (_loading) return const Center(child: CircularProgressIndicator());
    if (d == null) return OpsErrorView(message: _error ?? tr(context, 'تعذر التحميل', 'Could not load'), onRetry: _load);
    final paused = d.flag('withdrawalsPaused');
    final approvals = d.integer('pendingApprovals');
    final overdue = d.integer('overdueWithdrawals');
    final openDiff = d.dbl('openDifference');
    return RefreshIndicator(
      onRefresh: _load,
      child: ListView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.fromLTRB(14, 12, 14, kOpsBottomGap),
        children: [
          if (_error != null) OpsNote(_error!, tone: OpsTone.danger),
          OpsCard(
            borderColor: paused ? AppColors.dangerBorder : null,
            child: Row(children: [
              Icon(paused ? Icons.pause_circle_outline : Icons.play_circle_outline,
                  color: paused ? AppColors.dangerDark : AppColors.successDark),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  paused ? tr(context, 'السحوبات متوقفة', 'Withdrawals paused') : tr(context, 'السحوبات شغّالة', 'Withdrawals running'),
                  style: TextStyle(fontWeight: FontWeight.w800, color: paused ? AppColors.dangerDark : AppColors.ink),
                ),
              ),
              Switch(value: !paused, onChanged: (v) => _togglePause(!v)),
            ]),
          ),
          OpsSectionTitle(
            tr(context, 'مستني قرارك', 'Waiting for you'),
          ),
          const FinanceGateTiles(fs: false),
          if (approvals > 0)
          OpsCard(
            onTap: () => _open(const FinanceApprovalsScreen()),
            borderColor: approvals > 0 ? AppColors.warningDark : null,
            child: Row(children: [
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(tr(context, 'موافقات قديمة', 'Older approvals'), style: TextStyle(fontWeight: FontWeight.w800, color: AppColors.ink)),
                  Text(tr(context, 'طلبات اتعملت قبل نظام الموافقات الجديد', 'Requests made before the new approvals'),
                      style: TextStyle(fontSize: 12, color: AppColors.textSecondary)),
                ]),
              ),
              OpsBadge('$approvals', tone: approvals > 0 ? OpsTone.warning : OpsTone.neutral),
            ]),
          ),
          OpsSectionTitle(tr(context, 'أداء المالية', 'Finance performance')),
          OpsStatsRow(tiles: [
            OpsStatTile(
              value: '$overdue',
              label: tr(context, 'سحب متأخر +24 ساعة', 'Overdue 24h+'),
              color: overdue > 0 ? AppColors.dangerDark : AppColors.successDark,
              onTap: () => _open(const PayoutsScreen(type: 'withdrawals')),
            ),
            OpsStatTile(
              value: tr(context, '${d.dbl('avgWithdrawalHours')} س', '${d.dbl('avgWithdrawalHours')}h'),
              label: tr(context, 'متوسط تنفيذ السحب', 'Avg payout time'),
            ),
            OpsStatTile(
              value: '${d.integer('daysClosed')}/${d.integer('daysInMonth')}',
              label: tr(context, 'أيام اتقفلت الشهر ده', 'Days closed'),
              color: d.integer('daysClosed') < d.integer('daysInMonth') ? AppColors.warningDark : AppColors.successDark,
              onTap: () => _open(const FinanceDayCloseScreen()),
            ),
          ]),
          const SizedBox(height: 8),
          OpsCard(
            child: Column(children: [
              _line(tr(context, 'سحوبات مستنية', 'Pending withdrawals'), '${d.integer('pendingWithdrawals')}'),
              _line(tr(context, 'شحن مستني', 'Pending top-ups'), '${d.integer('pendingTopUps')}'),
              _line(tr(context, 'قرارات المدير التنفيذي مستنية', 'Pending executive decisions'), '${d.integer('pendingDecisions')}'),
              _line(tr(context, 'حسابات السحب فيها متعلّق', 'Held accounts'), '${d.integer('activeHolds')}',
                  onTap: () => _open(const FinanceHoldsScreen())),
              _line(tr(context, 'فروق قفل اليوم الشهر ده', 'Day-close differences'), '${platformMoney(openDiff)} ${tr(context, 'ج.م', 'EGP')}',
                  color: openDiff.abs() >= 0.01 ? AppColors.dangerDark : null),
            ]),
          ),
          OpsSectionTitle(tr(context, 'التحكمات', 'Controls')),
          OpsCard(
            padding: EdgeInsets.zero,
            child: Column(children: [
              OpsMenuTile(
                icon: Icons.tune,
                title: tr(context, 'الإعدادات المالية', 'Finance settings'),
                hint: tr(context, 'حدود الشحن والسحب، الرسوم، طرق التحويل، الموافقة التانية', 'Limits, fees, methods, second approval'),
                onTap: () => _open(const AdminFinanceSettingsScreen()),
              ),
              OpsMenuTile(
                icon: Icons.history,
                title: tr(context, 'سجل تغييرات الإعدادات', 'Settings log'),
                onTap: () => _open(const FinanceSettingsLogScreen()),
              ),
              OpsMenuTile(
                icon: Icons.workspace_premium_outlined,
                title: tr(context, 'أسعار ومدد باقات الإعلانات', 'Ad plan prices & durations'),
                hint: tr(context, 'العادية ومميز و VIP: السعر والأيام، على الجديد بس والمالية بتتبلغ', 'Standard, Featured, VIP: price and days, for new ads only; finance notified'),
                onTap: () => showPromotionPricesSheet(context),
              ),
              OpsMenuTile(
                icon: Icons.percent,
                title: tr(context, 'النسب والأسعار (اطلب تعديل)', 'Rates & prices (request a change)'),
                hint: tr(context, 'التجار، التوصيل، الخدمات، الدفع عند الاستلام، رسوم الكاش', 'Merchants, delivery, services, COD, cash fee'),
                onTap: () => _open(const AdminRatesScreen()),
              ),
            ]),
          ),
          OpsSectionTitle(tr(context, 'الفلوس', 'Money')),
          OpsCard(
            padding: EdgeInsets.zero,
            child: Column(children: [
              OpsMenuTile(
                icon: Icons.account_balance_outlined,
                title: tr(context, 'محفظة التطبيق', 'Platform wallet'),
                onTap: () => _open(const PlatformWalletScreen()),
              ),
              OpsMenuTile(
                icon: Icons.atm_outlined,
                title: tr(context, 'حساب إيداع العهدة (IBAN)', 'Custody deposit account (IBAN)'),
                hint: tr(context, 'المناديب بيودعوا فيه العهدة، وأنت بس اللي تغيّره', 'Couriers deposit custody here; only you can change it'),
                onTap: () => _open(const AdminCustodyAccountScreen()),
              ),
              OpsMenuTile(
                icon: Icons.receipt_long_outlined,
                title: tr(context, 'تسليمات العهدة من المناديب', 'Courier custody hand-overs'),
                hint: tr(context, 'إيداعات بالإيصالات، تأكيد أو رفض', 'Deposits with receipts: confirm or reject'),
                onTap: () => _open(const CustodyDepositsScreen()),
              ),
              OpsMenuTile(
                icon: Icons.people_alt_outlined,
                title: tr(context, 'حسابات وكشوف حساب', 'Accounts & statements'),
                onTap: () => _open(const FinanceAccountsScreen()),
              ),
              OpsMenuTile(
                icon: Icons.north_east,
                title: tr(context, 'طابور الصرف', 'Payout queue'),
                onTap: () => _open(const PayoutsScreen()),
              ),
              OpsMenuTile(
                icon: Icons.gavel_outlined,
                title: tr(context, 'اعتراضات الخدمات', 'Service disputes'),
                hint: tr(context, 'فلوس خدمات محجوزة لحد القرار', 'Held service money awaiting a decision'),
                onTap: () => _open(const ServiceDisputesScreen()),
              ),
              OpsMenuTile(
                icon: Icons.delivery_dining_outlined,
                title: tr(context, 'مراجعة طلبات المناديب', 'Courier order review'),
                hint: tr(context, 'الصور وتأكيد المشرف والمالية', 'Photos, supervisor and finance confirmation'),
                onTap: () => _open(const CourierOrderReviewScreen(canSupervise: true, canFinance: true)),
              ),
              OpsMenuTile(
                icon: Icons.handshake_outlined,
                title: tr(context, 'مراجعة البيع بين المستخدمين', 'User deals review'),
                hint: tr(context, 'صور البائع والمشتري ومستحقات البائع', 'Seller / buyer photos and seller pay'),
                onTap: () => _open(const DealReviewScreen(canSupervise: true, canFinance: true)),
              ),
              OpsMenuTile(
                icon: Icons.lock_clock_outlined,
                title: tr(context, 'قفل الأيام', 'Day close'),
                onTap: () => _open(const FinanceDayCloseScreen()),
              ),
              OpsMenuTile(
                icon: Icons.history_edu,
                title: tr(context, 'سجل قرارات المالية', 'Finance activity'),
                onTap: () => _open(OpsPage(title: tr(context, 'سجل قرارات المالية', 'Finance activity'), body: const FinanceActivityTab())),
              ),
            ]),
          ),
        ],
      ),
    );
  }

  Widget _line(String label, String value, {Color? color, VoidCallback? onTap}) => InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 5),
          child: Row(children: [
            Expanded(child: Text(label, style: TextStyle(fontSize: 13, color: AppColors.textSecondary))),
            Text(value, style: TextStyle(fontSize: 13, fontWeight: FontWeight.w800, color: color ?? AppColors.ink)),
            if (onTap != null) Icon(Icons.chevron_left, size: 18, color: AppColors.textMuted),
          ]),
        ),
      );
}
