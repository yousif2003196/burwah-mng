import 'package:flutter/material.dart';
import 'package:barwah_app/core/widgets/motion.dart';
import 'package:barwah_app/core/theme/app_colors.dart';
import 'package:barwah_app/l10n/app_localizations.dart';
import 'package:barwah_app/core/widgets/motion_icon.dart';

class ServicesWalletWalletSummaryCard extends StatelessWidget {
  final AppLocalizations l10n;

  const ServicesWalletWalletSummaryCard({super.key, required this.l10n, this.balance, this.pending = 0});

  /// مجموع طلبات السحب اللي لسه بتتراجع عند المالية.
  final num pending;

  /// null = demo data; otherwise the real balance from the server.
  final num? balance;

  String get _money {
    final v = balance;
    if (v == null) return '';
    final s = v.round().toString();
    return s.replaceAllMapped(RegExp(r'\B(?=(\d{3})+(?!\d))'), (m) => ',');
  }

  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          gradient: AppColors.blueFill,
          border: AppColors.blueEdge,
          color: AppColors.primaryDark,
          borderRadius: BorderRadius.circular(17),
          boxShadow: [
            BoxShadow(
              color: AppColors.primaryDark.withValues(alpha: .12),
              blurRadius: 10,
              offset: const Offset(0, 4),
            ),
          ],
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                MotionIcon(
                  Icons.account_balance_wallet_outlined,
                  color: AppColors.infoBorder,
                  size: 20,
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    l10n.servicesWalletSummaryTitle,
                    style: TextStyle(
                      color: AppColors.info,
                      fontSize: 12,
                    ),
                  ),
                ),
                Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 8, vertical: 5),
                  decoration: BoxDecoration(
                    color: Colors.white.withValues(alpha: .08),
                    borderRadius: BorderRadius.circular(15),
                  ),
                  child: Row(
                    children: [
                      MotionIcon(Icons.circle,
                          color: AppColors.success, size: 7),
                      const SizedBox(width: 5),
                      Text(
                        l10n.servicesWalletLiveUpdate,
                        style: TextStyle(
                          color: AppColors.cardBorder,
                          fontSize: 9,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 18),
            Text(
              l10n.servicesWalletTotalBalance,
              style: TextStyle(
                color: AppColors.info,
                fontSize: 11,
              ),
            ),
            const SizedBox(height: 5),
            Text.rich(
              TextSpan(
                children: [
                  TextSpan(
                    text: balance == null ? '6,050 ' : '$_money ',
                    style: TextStyle(
                      color: Colors.white,
                      fontSize: 31,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                  TextSpan(
                    text: l10n.servicesProfileCurrency,
                    style: TextStyle(
                      color: AppColors.cardBorder,
                      fontSize: 13,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 18),
            Row(
              children: [
                Expanded(
                  child: ServicesWalletBalanceMetric(
                    title: l10n.servicesWalletAvailable,
                    amount: balance == null ? '4,850' : _money,
                    detail: l10n.servicesWalletReadyForTransfer,
                    icon: Icons.circle,
                    iconColor: AppColors.success,
                    l10n: l10n,
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: ServicesWalletBalanceMetric(
                    title: l10n.servicesWalletPending,
                    amount: balance == null
                        ? '1,200'
                        : pending.round().toString().replaceAllMapped(
                            RegExp(r'\B(?=(\d{3})+(?!\d))'), (m) => ','),
                    detail: l10n.localeName.startsWith('ar')
                        ? 'طلبات سحب بتتراجع'
                        : 'Withdrawals under review',
                    icon: Icons.hourglass_bottom,
                    iconColor: AppColors.warning,
                    l10n: l10n,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 9),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 9),
              decoration: BoxDecoration(
                color: Colors.white.withValues(alpha: .09),
                borderRadius: BorderRadius.circular(10),
              ),
              child: Row(
                children: [
                  MotionIcon(
                    Icons.verified_user_outlined,
                    color: AppColors.infoBorder,
                    size: 17,
                  ),
                  const SizedBox(width: 7),
                  Expanded(
                    child: Text(
                      l10n.servicesWalletMonthlyCommissions,
                      style: TextStyle(
                        color: AppColors.cardBorder,
                        fontSize: 10,
                      ),
                    ),
                  ),
                  CountText(
                    '3,500 ${l10n.servicesProfileCurrency}',
                    style: const TextStyle(
                      color: Colors.white,
                      fontWeight: FontWeight.w800,
                      fontSize: 12,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      );
}

class ServicesWalletBalanceMetric extends StatelessWidget {
  final String title;
  final String amount;
  final String detail;
  final IconData icon;
  final Color iconColor;
  final AppLocalizations l10n;

  const ServicesWalletBalanceMetric({super.key, 
    required this.title,
    required this.amount,
    required this.detail,
    required this.icon,
    required this.iconColor,
    required this.l10n,
  });

  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.all(10),
        decoration: BoxDecoration(
          color: Colors.white.withValues(alpha: .08),
          borderRadius: BorderRadius.circular(11),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(
                    title,
                    style: TextStyle(
                      color: AppColors.info,
                      fontSize: 9,
                    ),
                  ),
                ),
                MotionIcon(icon, color: iconColor, size: 9),
              ],
            ),
            const SizedBox(height: 7),
            CountText(
              '$amount ${l10n.servicesProfileCurrency}',
              style: const TextStyle(
                color: Colors.white,
                fontSize: 15,
                fontWeight: FontWeight.w800,
              ),
            ),
            const SizedBox(height: 3),
            Text(
              detail,
              style: TextStyle(color: iconColor, fontSize: 8),
            ),
          ],
        ),
      );
}
