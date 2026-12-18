import 'package:flutter/material.dart';

import 'package:barwah_app/core/di/injection_container.dart';
import 'package:barwah_app/core/network/json_read.dart';
import 'package:barwah_app/core/network/ops_api.dart';
import 'package:barwah_app/core/theme/app_colors.dart';
import 'package:barwah_app/core/widgets/ops_ui.dart';
import 'package:barwah_app/features/finance/data/datasources/finance_controls_api.dart';
import 'package:barwah_app/features/finance/presentation/screens/custody_deposits_screen.dart';
import 'package:barwah_app/features/finance/presentation/screens/courier_cash_limits_screen.dart';
import 'package:barwah_app/features/finance/presentation/screens/finance_approvals_screen.dart';
import 'package:barwah_app/features/finance/presentation/screens/finance_day_close_screen.dart';
import 'package:barwah_app/features/finance/presentation/screens/admin_rates_screen.dart';
import 'package:barwah_app/features/finance/presentation/screens/finance_gate_screen.dart';
import 'package:barwah_app/features/finance/presentation/screens/merchant_commissions_screen.dart';
import 'package:barwah_app/features/finance/presentation/screens/service_disputes_screen.dart';
import 'package:barwah_app/features/couriers_supervisor/presentation/screens/courier_order_review_screen.dart';
import 'package:barwah_app/features/products_unified/presentation/screens/deal_review_screen.dart';
import 'package:barwah_app/features/finance/presentation/screens/staff_pay_screen.dart';
import 'package:barwah_app/features/admin/presentation/screens/puse/puse_coupons_screen.dart';
import 'package:barwah_app/features/admin/presentation/screens/puse/puse_free_delivery_screen.dart';
import 'package:barwah_app/features/finance/presentation/screens/platform_wallet_screen.dart';
import 'package:barwah_app/features/finance/presentation/screens/wallet_topups_screen.dart';
import 'package:barwah_app/features/finance/presentation/screens/payouts_screen.dart';

/// الرئيسية بتاعة المشرف المالي، من السيرفر (`GET api/FinancialSupervisor/overview`):
/// اللي مستنيه (سحوبات، قرارات المدير التنفيذي، إيداعات العهدة)، فلوس الناس اللي
/// عند التطبيق، إيرادات التطبيق، وحركة الفلوس في الفترة.
class FinanceOverviewScreen extends StatefulWidget {
  const FinanceOverviewScreen({super.key, required this.onLogout});

  final VoidCallback onLogout;

  @override
  State<FinanceOverviewScreen> createState() => _FinanceOverviewScreenState();
}

class _FinanceOverviewScreenState extends State<FinanceOverviewScreen>
    with AutomaticKeepAliveClientMixin<FinanceOverviewScreen> {
  static const _periods = ['today', 'week', 'month'];
  static const _path = 'api/FinancialSupervisor/overview';

  int _period = 2;
  Map<String, dynamic>? _data;
  String? _error;
  bool _loading = true;

  /// أيام فاتت ما اتقفلتش، وطلباتي اللي مستنية الأدمن، وهل السحب متوقف.
  List<String> _openDays = const [];
  List<Map<String, dynamic>> _myApprovals = const [];
  bool _paused = false;

  OpsApi get _api => sl<OpsApi>();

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
    final r = await OpsApi.guard(() async => asJson(await _api.get(_path, query: {'period': _periods[_period]})));
    final controls = FinanceControlsApi();
    final day = await OpsApi.guard(() => controls.dayClose());
    final mine = await OpsApi.guard(() => controls.approvals(mine: true));
    final settings = await OpsApi.guard(() => controls.settings());
    if (!mounted) return;
    day.fold((_) {}, (d) => _openDays = d.strs('openDays'));
    mine.fold((_) {}, (l) => _myApprovals = l);
    settings.fold((_) {}, (s) => _paused = s.flag('withdrawalsPaused'));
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
    await Navigator.of(context).push(MaterialPageRoute(builder: (_) => page));
    if (mounted) _load();
  }

  @override
  Widget build(BuildContext context) {
    super.build(context);
    final data = _data;
    if (_loading) return const Center(child: CircularProgressIndicator());
    if (data == null) {
      return OpsErrorView(message: _error ?? tr(context, 'تعذر تحميل البيانات', 'Could not load'), onRetry: _load);
    }
    final queues = data.obj('queues');
    final withdrawals = queues.obj('withdrawals');
    final requests = queues.obj('financeRequests');
    final deposits = queues.obj('custodyDeposits');
    final topUps = queues.obj('topUps');
    final wallets = data.obj('wallets');
    final platform = data.obj('platform');
    final flow = data.obj('flow');
    final waiting = withdrawals.integer('count') + requests.integer('count') + deposits.integer('count') + topUps.integer('count');

    return RefreshIndicator(
      onRefresh: _load,
      child: ListView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.fromLTRB(14, 12, 14, kOpsBottomGap),
        children: [
          OpsSegmented(
            labels: [tr(context, 'النهارده', 'Today'), tr(context, 'آخر 7 أيام', 'Last 7 days'), tr(context, 'الشهر ده', 'This month')],
            index: _period,
            onChanged: (i) {
              setState(() => _period = i);
              _load();
            },
          ),
          if (_error != null) OpsNote(_error!, tone: OpsTone.danger),
          if (_paused)
            OpsNote(tr(context, 'الأدمن وقّف تنفيذ السحوبات مؤقتًا. الطلبات بتتجمع لحد ما يرجّعها.', 'Admin paused withdrawals.'),
                tone: OpsTone.danger),
          if (_openDays.isNotEmpty)
            OpsCard(
              onTap: () => _open(const FinanceDayCloseScreen()),
              borderColor: AppColors.dangerBorder,
              child: Row(children: [
                Icon(Icons.lock_clock_outlined, color: AppColors.dangerDark),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    tr(context, '${_openDays.length} يوم ما اتقفلش. طابق رصيد البنك واقفله.', '${_openDays.length} days not closed.'),
                    style: TextStyle(fontWeight: FontWeight.w800, color: AppColors.dangerDark),
                  ),
                ),
                Icon(Icons.chevron_left, color: AppColors.textMuted),
              ]),
            ),

          // ───── مستني قرارك ─────
          OpsSectionTitle(
            tr(context, 'مستني قرارك', 'Waiting for you'),
            trailing: waiting == 0 ? OpsBadge(tr(context, 'مفيش حاجة متأخرة', 'All clear'), tone: OpsTone.success) : null,
          ),
          _QueueCard(
            icon: Icons.account_balance_wallet_outlined,
            title: tr(context, 'طلبات سحب من المحافظ', 'Wallet withdrawals'),
            count: withdrawals.integer('count'),
            amount: withdrawals.dbl('amount'),
            oldest: withdrawals.date('oldestAt'),
            details: _accounts(context, withdrawals.obj('byAccount'), (m) => '${m.integer('count')}'),
            onTap: () => _open(const PayoutsScreen(type: 'withdrawals')),
          ),
          _QueueCard(
            icon: Icons.add_card_outlined,
            title: tr(context, 'طلبات شحن المحافظ', 'Wallet top-ups'),
            hint: tr(context, 'إيداعات العملاء والتجار، راجع الإيصال واعتمد', 'Customer and merchant deposits to verify'),
            count: topUps.integer('count'),
            amount: topUps.dbl('amount'),
            onTap: () => _open(const WalletTopUpsScreen()),
          ),
          _QueueCard(
            icon: Icons.gavel_outlined,
            title: tr(context, 'قرارات فلوس من المدير التنفيذي', "Executive's payout decisions"),
            hint: tr(context, 'تعويضات شكاوى، استرداد أوردرات، صرف أرباح كابتن', 'Compensations, refunds, captain payouts'),
            count: requests.integer('count'),
            amount: requests.dbl('amount'),
            oldest: requests.date('oldestAt'),
            onTap: () => _open(const PayoutsScreen(type: 'decisions')),
          ),
          _QueueCard(
            icon: Icons.savings_outlined,
            title: tr(context, 'إيداعات عهدة مشرفين المناديب', 'Couriers custody deposits'),
            hint: tr(context, 'كاش المناديب اللي اتورّد للبنك، محتاج تأكيد', 'Courier cash deposited to the bank, to confirm'),
            count: deposits.integer('count'),
            amount: deposits.dbl('amount'),
            oldest: deposits.date('oldestAt'),
            onTap: () => _open(const CustodyDepositsScreen()),
          ),

          if (_myApprovals.isNotEmpty)
            _QueueCard(
              icon: Icons.outbox_outlined,
              title: tr(context, 'طلباتي مستنية موافقة الأدمن', 'My requests awaiting admin'),
              hint: tr(context, 'تسويات، سحوبات فوق الحد، إلغاء مصروفات', 'Adjustments, large withdrawals, voids'),
              count: _myApprovals.length,
              amount: _myApprovals.fold<double>(0, (s, a) => s + a.dbl('amount').abs()),
              oldest: _myApprovals.map((a) => a.date('requestedAt')).whereType<DateTime>().fold<DateTime?>(
                  null, (m, d) => m == null || d.isBefore(m) ? d : m),
              onTap: () => _open(const FinanceApprovalsScreen(mine: true)),
            ),

          // ───── موافقات الأدمن والنسب ─────
          const SizedBox(height: 6),
          OpsSectionTitle(tr(context, 'الأدمن والنسب والأسعار', 'Admin, rates & prices')),
          FinanceGateTiles(fs: true, extra: [
            OpsMenuTile(
              icon: Icons.percent,
              title: tr(context, 'النسب والأسعار', 'Rates & prices'),
              hint: tr(context, 'عمولة التجار، سعر التوصيل، الدفع عند الاستلام، الخدمات، الكاش', 'Merchants, delivery, COD, services, cash'),
              onTap: () => _open(const AdminRatesScreen()),
            ),
            OpsMenuTile(
              icon: Icons.storefront_outlined,
              title: tr(context, 'عمولة كل تاجر', 'Per-merchant commission'),
              onTap: () => _open(const MerchantCommissionsScreen()),
            ),
            OpsMenuTile(
              icon: Icons.confirmation_number_outlined,
              title: tr(context, 'كوبونات الخصم', 'Discount coupons'),
              hint: tr(context, 'كل الكوبونات واستخدامها ومين متحمّلها، والموافقة على الجديد', 'All coupons, their use and who pays; approve new ones'),
              onTap: () => _open(const PuseCouponsScreen()),
            ),
            OpsMenuTile(
              icon: Icons.local_shipping_outlined,
              title: tr(context, 'التوصيل المجاني', 'Free delivery'),
              hint: tr(context, 'الإعدادات الحالية وتكلفتها على التطبيق والتجار', 'Current settings and their cost'),
              onTap: () => _open(const PuseFreeDeliveryScreen()),
            ),
            OpsMenuTile(
              icon: Icons.badge_outlined,
              title: tr(context, 'مرتبات ونسب الموظفين', 'Staff salaries & shares'),
              hint: tr(context, 'مرتب ونسبة كل مشرف ومدير حركة والمدير التنفيذي', 'Each supervisor, traffic manager & executive director'),
              onTap: () => _open(const StaffPayScreen()),
            ),
            OpsMenuTile(
              icon: Icons.gavel_outlined,
              title: tr(context, 'اعتراضات الخدمات', 'Service disputes'),
              hint: tr(context, 'فلوس خدمات محجوزة لحد قرارك', 'Held service money awaiting you'),
              onTap: () => _open(const ServiceDisputesScreen()),
            ),
            OpsMenuTile(
              icon: Icons.speed_outlined,
              title: tr(context, 'حدود العهدة', 'Courier cash limits'),
              hint: tr(context, 'أقصى كاش مع المندوب: الحد العام، المحافظات، والمناديب', 'Max cash per courier: general, governorates, couriers'),
              onTap: () => _open(const CourierCashLimitsScreen()),
            ),
            OpsMenuTile(
              icon: Icons.delivery_dining_outlined,
              title: tr(context, 'مستحقات المناديب المعلّقة', 'Held courier pay'),
              hint: tr(context, 'أكّد إن فلوس الطلب دخلت المحفظة عشان تتوزع', 'Confirm the money arrived so it is split'),
              onTap: () => _open(const CourierOrderReviewScreen(canSupervise: false, canFinance: true)),
            ),
            OpsMenuTile(
              icon: Icons.handshake_outlined,
              title: tr(context, 'مستحقات البائعين المعلّقة', 'Held seller pay'),
              hint: tr(context, 'بيع بين المستخدمين: اتأكد من المبلغ وأودع مستحقات البائع',
                  'User deals: check the money, then deposit the seller’s pay'),
              onTap: () => _open(const DealReviewScreen(canSupervise: false, canFinance: true)),
            ),
          ]),

          // ───── محفظة التطبيق ─────
          const SizedBox(height: 6),
          OpsSectionTitle(tr(context, 'محفظة التطبيق', 'Platform wallet')),
          OpsCard(
            onTap: () => _open(const PlatformWalletScreen()),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Row(children: [
                Expanded(
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Text(tr(context, 'الرصيد', 'Balance'), style: TextStyle(fontSize: 12, color: AppColors.textSecondary)),
                    Text('${_money(platform.dbl('balance'))} ${tr(context, 'ج.م', 'EGP')}',
                        style: TextStyle(fontSize: 24, fontWeight: FontWeight.w900, color: AppColors.ink)),
                  ]),
                ),
                Icon(Icons.chevron_left, color: AppColors.textMuted),
              ]),
              const SizedBox(height: 6),
              Text(
                tr(context, 'في الفترة: داخل ${_money(platform.dbl('in'))} · خارج ${_money(platform.dbl('out'))} · الصافي ${_money(platform.dbl('net'))}',
                    'In period: in ${_money(platform.dbl('in'))} · out ${_money(platform.dbl('out'))} · net ${_money(platform.dbl('net'))}'),
                style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w700, color: AppColors.successDark),
              ),
              const SizedBox(height: 8),
              if (platform.objs('byKind').isEmpty)
                Text(tr(context, 'مفيش حركات في الفترة دي', 'No entries in this period'),
                    style: TextStyle(fontSize: 12, color: AppColors.textMuted))
              else
                for (final k in platform.objs('byKind'))
                  _Line('${isArabic(context) ? k.str('label') : k.str('labelEn', k.str('label'))} (${k.integer('count')})', k.dbl('amount')),
            ]),
          ),

          // ───── فلوس الناس اللي عند التطبيق ─────
          OpsSectionTitle(tr(context, 'أرصدة المحافظ (فلوس الناس عندنا)', 'Wallet balances (owed to users)')),
          OpsCard(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text('${_money(wallets.dbl('total'))} ${tr(context, 'ج.م', 'EGP')}',
                  style: TextStyle(fontSize: 22, fontWeight: FontWeight.w900, color: AppColors.ink)),
              const SizedBox(height: 8),
              for (final e in _accounts(context, wallets.obj('byAccount'), (m) => _money(m.dbl('total'))))
                Padding(
                  padding: const EdgeInsets.only(bottom: 4),
                  child: Text(e, style: TextStyle(fontSize: 13, color: AppColors.textSecondary)),
                ),
              if (wallets.dbl('negative') < 0) ...[
                const SizedBox(height: 6),
                OpsBadge(
                  tr(context, 'مديونيات على أصحابها: ${_money(-wallets.dbl('negative'))} ج.م', 'Owed by users: ${_money(-wallets.dbl('negative'))} EGP'),
                  tone: OpsTone.warning,
                ),
              ],
            ]),
          ),

          // ───── حركة الفلوس ─────
          OpsSectionTitle(tr(context, 'حركة الفلوس في الفترة', 'Money movement')),
          OpsStatsRow(tiles: [
            OpsStatTile(
              value: _money(flow.dbl('paidOut')),
              label: tr(context, 'اتصرف', 'Paid out'),
              color: AppColors.dangerDark,
            ),
            OpsStatTile(
              value: _money(flow.dbl('cashIn')),
              label: tr(context, 'دخل (عهدة + شحن)', 'Cash in'),
              color: AppColors.successDark,
            ),
            OpsStatTile(
              value: '${flow.obj('reversals').integer('count')}',
              label: tr(context, 'مرتجعات بوابة الدفع', 'Gateway refunds'),
              color: AppColors.warningDark,
            ),
          ]),
          const SizedBox(height: 8),
          OpsCard(
            child: Column(children: [
              _Line(tr(context, 'سحوبات اتنفذت (${flow.obj('withdrawalsPaid').integer('count')})', 'Withdrawals paid (${flow.obj('withdrawalsPaid').integer('count')})'),
                  flow.obj('withdrawalsPaid').dbl('amount')),
              _Line(tr(context, 'قرارات اتنفذت (${flow.obj('requestsExecuted').integer('count')})', 'Decisions executed (${flow.obj('requestsExecuted').integer('count')})'),
                  flow.obj('requestsExecuted').dbl('amount')),
              _Line(tr(context, 'عهدة اتأكدت (${flow.obj('custodyConfirmed').integer('count')})', 'Custody confirmed (${flow.obj('custodyConfirmed').integer('count')})'),
                  flow.obj('custodyConfirmed').dbl('amount')),
              _Line(tr(context, 'شحن محافظ اتقبل (${flow.obj('topUpsApproved').integer('count')})', 'Top-ups approved (${flow.obj('topUpsApproved').integer('count')})'),
                  flow.obj('topUpsApproved').dbl('amount')),
              _Line(tr(context, 'مرتجعات بوابة الدفع', 'Gateway refunds'), flow.obj('reversals').dbl('amount')),
            ]),
          ),

        ],
      ),
    );
  }

  /// سطر لكل نوع حساب: عملاء / تجار / مناديب / مشرفين.
  static List<String> _accounts(BuildContext context, Map<String, dynamic> byAccount, String Function(Map<String, dynamic>) value) {
    String name(String k) => switch (k) {
          'merchants' => tr(context, 'تجار', 'Merchants'),
          'couriers' => tr(context, 'مناديب', 'Couriers'),
          'staff' => tr(context, 'مشرفين', 'Staff'),
          _ => tr(context, 'عملاء ومقدمي خدمات', 'Customers & providers'),
        };
    return [
      for (final k in ['customers', 'merchants', 'couriers', 'staff'])
        if (byAccount[k] is Map) '${name(k)}: ${value(Map<String, dynamic>.from(byAccount[k] as Map))}',
    ];
  }
}

String _money(double v) {
  final negative = v < 0;
  final fixed = v.abs().toStringAsFixed(v.abs() % 1 == 0 ? 0 : 2);
  final parts = fixed.split('.');
  final digits = parts[0];
  final buf = StringBuffer();
  for (var i = 0; i < digits.length; i++) {
    if (i > 0 && (digits.length - i) % 3 == 0) buf.write(',');
    buf.write(digits[i]);
  }
  return '${negative ? '-' : ''}$buf${parts.length > 1 ? '.${parts[1]}' : ''}';
}

class _QueueCard extends StatelessWidget {
  const _QueueCard({
    required this.icon,
    required this.title,
    required this.count,
    required this.amount,
    required this.onTap,
    this.hint,
    this.oldest,
    this.details = const [],
  });

  final IconData icon;
  final String title;
  final String? hint;
  final int count;
  final double amount;
  final DateTime? oldest;
  final List<String> details;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final hours = oldest == null ? 0 : DateTime.now().toUtc().difference(oldest!.toUtc()).inHours;
    final overdue = count > 0 && hours >= 24;
    return OpsCard(
      onTap: onTap,
      borderColor: overdue ? AppColors.dangerBorder : null,
      child: Row(children: [
        Container(
          width: 44,
          height: 44,
          decoration: BoxDecoration(
            color: count == 0 ? AppColors.surfaceMuted : (overdue ? AppColors.dangerLight : AppColors.warningLight),
            borderRadius: BorderRadius.circular(14),
          ),
          child: Icon(icon, color: count == 0 ? AppColors.textMuted : (overdue ? AppColors.dangerDark : AppColors.warningDark)),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(title, style: TextStyle(fontWeight: FontWeight.w800, color: AppColors.ink)),
            if (hint != null) Text(hint!, style: TextStyle(fontSize: 11.5, color: AppColors.textSecondary)),
            const SizedBox(height: 4),
            Text(
              count == 0
                  ? tr(context, 'مفيش طلبات مستنية', 'Nothing waiting')
                  : tr(context, '$count طلب · ${_money(amount)} ج.م', '$count · ${_money(amount)} EGP'),
              style: TextStyle(fontSize: 13, fontWeight: FontWeight.w700, color: count == 0 ? AppColors.textMuted : AppColors.ink),
            ),
            if (count > 0 && details.isNotEmpty)
              Text(details.join(' · '), style: TextStyle(fontSize: 11.5, color: AppColors.textSecondary)),
            if (count > 0 && oldest != null)
              Text(
                hours >= 24
                    ? tr(context, 'أقدم طلب مستني من ${hours ~/ 24} يوم', 'Oldest waiting ${hours ~/ 24}d')
                    : tr(context, 'أقدم طلب مستني من $hours ساعة', 'Oldest waiting ${hours}h'),
                style: TextStyle(fontSize: 11.5, fontWeight: FontWeight.w700, color: overdue ? AppColors.dangerDark : AppColors.textSecondary),
              ),
          ]),
        ),
        Icon(Icons.chevron_left, color: AppColors.textMuted),
      ]),
    );
  }
}

class _Line extends StatelessWidget {
  const _Line(this.label, this.value);

  final String label;
  final double value;

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.symmetric(vertical: 3),
        child: Row(children: [
          Expanded(child: Text(label, style: TextStyle(fontSize: 13, color: AppColors.textSecondary))),
          Text('${_money(value)} ${tr(context, 'ج.م', 'EGP')}',
              style: TextStyle(fontSize: 13, fontWeight: FontWeight.w800, color: AppColors.ink)),
        ]),
      );
}
